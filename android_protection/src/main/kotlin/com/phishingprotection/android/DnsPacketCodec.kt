package com.phishingprotection.android

import java.util.Locale

data class DnsQuestion(
    val transactionId: Int,
    val flags: Int,
    val domain: String,
    val qType: Int,
    val qClass: Int,
    val questionEndOffset: Int,
)

/**
 * Minimal RFC 1035 DNS query parser & local NXDOMAIN response builder.
 */
object DnsPacketCodec {
    private const val DNS_HEADER_LEN = 12
    private const val MAX_DOMAIN_LEN = 255

    fun parseQuery(packet: ByteArray): DnsQuestion? {
        if (packet.size < DNS_HEADER_LEN + 5) return null

        val flags = IpUdpPacket.readUInt16(packet, 2)
        val isResponse = (flags and 0x8000) != 0
        if (isResponse) return null

        val qdCount = IpUdpPacket.readUInt16(packet, 4)
        if (qdCount < 1) return null

        var offset = DNS_HEADER_LEN
        val labels = mutableListOf<String>()
        var totalChars = 0

        while (offset < packet.size) {
            val len = packet[offset].toInt() and 0xFF
            offset += 1
            if (len == 0) {
                break
            }
            // Reject pointers or invalid label lengths in the query question
            if ((len and 0xC0) != 0 || len > 63 || offset + len > packet.size) {
                return null
            }
            totalChars += len + 1
            if (totalChars > MAX_DOMAIN_LEN) return null

            val label = String(packet, offset, len, Charsets.US_ASCII)
            labels.add(label)
            offset += len
        }

        if (labels.isEmpty() || offset + 4 > packet.size) return null

        val qType = IpUdpPacket.readUInt16(packet, offset)
        val qClass = IpUdpPacket.readUInt16(packet, offset + 2)
        val domain = labels.joinToString(".").lowercase(Locale.ROOT).trimEnd('.')
        if (domain.isEmpty()) return null

        return DnsQuestion(
            transactionId = IpUdpPacket.readUInt16(packet, 0),
            flags = flags,
            domain = domain,
            qType = qType,
            qClass = qClass,
            questionEndOffset = offset + 4,
        )
    }

    /**
     * Synthesizes an RFC 1035 NXDOMAIN (RCODE = 3) response for blocked domains.
     */
    fun buildNxDomainResponse(queryPacket: ByteArray, question: DnsQuestion): ByteArray {
        val questionSliceLen = question.questionEndOffset - DNS_HEADER_LEN
        val out = ByteArray(DNS_HEADER_LEN + questionSliceLen)

        // Transaction ID
        out[0] = queryPacket[0]
        out[1] = queryPacket[1]

        // Flags: QR=1, preserve Opcode & RD, set RA=1, RCODE=3 (NXDOMAIN)
        val preserved = question.flags and 0x7900
        val replyFlags = 0x8083 or preserved
        out[2] = ((replyFlags ushr 8) and 0xFF).toByte()
        out[3] = (replyFlags and 0xFF).toByte()

        // QDCOUNT = 1, ANCOUNT = 0, NSCOUNT = 0, ARCOUNT = 0
        out[4] = 0
        out[5] = 1
        // Bytes 6..11 remain 0

        System.arraycopy(queryPacket, DNS_HEADER_LEN, out, DNS_HEADER_LEN, questionSliceLen)
        return out
    }
}
