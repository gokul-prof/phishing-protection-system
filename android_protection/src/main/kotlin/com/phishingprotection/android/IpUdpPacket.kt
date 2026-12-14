package com.phishingprotection.android

/**
 * Pure IPv4 + UDP packet parser & serializer for DNS-only VPN TUN handling.
 * Avoids touching TCP/HTTPS traffic; only handles UDP packets bound for port 53.
 */
data class ParsedUdpPacket(
    val srcIp: ByteArray,
    val dstIp: ByteArray,
    val srcPort: Int,
    val dstPort: Int,
    val payload: ByteArray,
) {
    override fun equals(other: Any?): Boolean {
        if (this === other) return true
        if (other !is ParsedUdpPacket) return false
        return srcIp.contentEquals(other.srcIp) &&
            dstIp.contentEquals(other.dstIp) &&
            srcPort == other.srcPort &&
            dstPort == other.dstPort &&
            payload.contentEquals(other.payload)
    }

    override fun hashCode(): Int {
        var result = srcIp.contentHashCode()
        result = 31 * result + dstIp.contentHashCode()
        result = 31 * result + srcPort
        result = 31 * result + dstPort
        result = 31 * result + payload.contentHashCode()
        return result
    }
}

object IpUdpPacket {
    private const val IPV4_HEADER_MIN_LEN = 20
    private const val UDP_HEADER_LEN = 8
    private const val PROTOCOL_UDP = 17
    const val DNS_PORT = 53

    fun parseIpv4Udp(packet: ByteArray, length: Int = packet.size): ParsedUdpPacket? {
        if (length < IPV4_HEADER_MIN_LEN + UDP_HEADER_LEN || length > packet.size) return null

        val version = (packet[0].toInt() ushr 4) and 0x0F
        if (version != 4) return null

        val ihl = (packet[0].toInt() and 0x0F) * 4
        if (ihl < IPV4_HEADER_MIN_LEN || length < ihl + UDP_HEADER_LEN) return null

        val totalLength = readUInt16(packet, 2)
        if (totalLength < ihl + UDP_HEADER_LEN || totalLength > length) return null

        val protocol = packet[9].toInt() and 0xFF
        if (protocol != PROTOCOL_UDP) return null

        val srcIp = packet.copyOfRange(12, 16)
        val dstIp = packet.copyOfRange(16, 20)

        val srcPort = readUInt16(packet, ihl)
        val dstPort = readUInt16(packet, ihl + 2)
        val udpLength = readUInt16(packet, ihl + 4)
        if (udpLength < UDP_HEADER_LEN || ihl + udpLength > totalLength) return null

        val payload = packet.copyOfRange(ihl + UDP_HEADER_LEN, ihl + udpLength)
        return ParsedUdpPacket(
            srcIp = srcIp,
            dstIp = dstIp,
            srcPort = srcPort,
            dstPort = dstPort,
            payload = payload,
        )
    }

    fun buildIpv4UdpReply(
        request: ParsedUdpPacket,
        replyPayload: ByteArray,
        packetId: Int = 1,
    ): ByteArray {
        val udpLength = UDP_HEADER_LEN + replyPayload.size
        val totalLength = IPV4_HEADER_MIN_LEN + udpLength
        val out = ByteArray(totalLength)

        // IPv4 header (20 bytes, src/dst swapped)
        out[0] = 0x45 // Version 4, IHL 5 (20 bytes)
        out[1] = 0x00
        writeUInt16(out, 2, totalLength)
        writeUInt16(out, 4, packetId and 0xFFFF)
        out[6] = 0x40 // Don't fragment
        out[7] = 0x00
        out[8] = 64 // TTL
        out[9] = PROTOCOL_UDP.toByte()
        // Checksum bytes 10..11 left 0 before computing
        System.arraycopy(request.dstIp, 0, out, 12, 4)
        System.arraycopy(request.srcIp, 0, out, 16, 4)
        val ipChecksum = onesComplementChecksum(out, 0, IPV4_HEADER_MIN_LEN)
        writeUInt16(out, 10, ipChecksum)

        // UDP header (8 bytes, srcPort/dstPort swapped)
        val udpOffset = IPV4_HEADER_MIN_LEN
        writeUInt16(out, udpOffset, request.dstPort)
        writeUInt16(out, udpOffset + 2, request.srcPort)
        writeUInt16(out, udpOffset + 4, udpLength)
        // Payload
        System.arraycopy(replyPayload, 0, out, udpOffset + UDP_HEADER_LEN, replyPayload.size)

        val udpChecksum = computeUdpChecksum(
            srcIp = request.dstIp,
            dstIp = request.srcIp,
            udpSegment = out,
            udpOffset = udpOffset,
            udpLength = udpLength,
        )
        writeUInt16(out, udpOffset + 6, if (udpChecksum == 0) 0xFFFF else udpChecksum)
        return out
    }

    fun readUInt16(bytes: ByteArray, offset: Int): Int =
        ((bytes[offset].toInt() and 0xFF) shl 8) or (bytes[offset + 1].toInt() and 0xFF)

    private fun writeUInt16(bytes: ByteArray, offset: Int, value: Int) {
        bytes[offset] = ((value ushr 8) and 0xFF).toByte()
        bytes[offset + 1] = (value and 0xFF).toByte()
    }

    fun onesComplementChecksum(data: ByteArray, offset: Int, length: Int): Int {
        var sum = sum16BitWords(0L, data, offset, length)
        return finalizeChecksum(sum)
    }

    private fun computeUdpChecksum(
        srcIp: ByteArray,
        dstIp: ByteArray,
        udpSegment: ByteArray,
        udpOffset: Int,
        udpLength: Int,
    ): Int {
        var sum = 0L
        sum = sum16BitWords(sum, srcIp, 0, 4)
        sum = sum16BitWords(sum, dstIp, 0, 4)
        sum += PROTOCOL_UDP.toLong()
        sum += udpLength.toLong()
        sum = sum16BitWords(sum, udpSegment, udpOffset, udpLength)
        return finalizeChecksum(sum)
    }

    private fun sum16BitWords(initial: Long, data: ByteArray, offset: Int, length: Int): Long {
        var sum = initial
        var i = 0
        while (i + 1 < length) {
            val word = ((data[offset + i].toInt() and 0xFF) shl 8) or
                (data[offset + i + 1].toInt() and 0xFF)
            sum += word.toLong()
            i += 2
        }
        if (i < length) {
            val padded = (data[offset + i].toInt() and 0xFF) shl 8
            sum += padded.toLong()
        }
        return sum
    }

    private fun finalizeChecksum(rawSum: Long): Int {
        var sum = rawSum
        while ((sum ushr 16) != 0L) {
            sum = (sum and 0xFFFF) + (sum ushr 16)
        }
        return sum.inv().toInt() and 0xFFFF
    }
}
