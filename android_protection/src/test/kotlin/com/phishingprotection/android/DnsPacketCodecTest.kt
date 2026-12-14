package com.phishingprotection.android

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

class DnsPacketCodecTest {
    private fun sampleQuery(domain: String): ByteArray {
        val header = byteArrayOf(
            0xAB.toByte(), 0xCD.toByte(),
            0x01, 0x00, // RD=1
            0x00, 0x01, // QDCOUNT=1
            0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        )
        val body = mutableListOf<Byte>()
        for (label in domain.split('.')) {
            val bytes = label.toByteArray(Charsets.US_ASCII)
            body.add(bytes.size.toByte())
            bytes.forEach { body.add(it) }
        }
        body.add(0)
        body.addAll(listOf(0x00, 0x01, 0x00, 0x01)) // QTYPE=A, QCLASS=IN
        return header + body.toByteArray()
    }

    @Test
    fun `parses standard dns query and normalizes domain`() {
        val query = sampleQuery("Login.Evil-Phish.COM")
        val parsed = DnsPacketCodec.parseQuery(query)
        assertNotNull(parsed)
        assertEquals(0xABCD, parsed.transactionId)
        assertEquals("login.evil-phish.com", parsed.domain)
        assertEquals(1, parsed.qType)
        assertEquals(1, parsed.qClass)
    }

    @Test
    fun `builds nxdomain reply preserving transaction id and question`() {
        val query = sampleQuery("phishing-test.invalid")
        val question = DnsPacketCodec.parseQuery(query)
        assertNotNull(question)

        val reply = DnsPacketCodec.buildNxDomainResponse(query, question)
        assertEquals(query[0], reply[0])
        assertEquals(query[1], reply[1])
        val flags = IpUdpPacket.readUInt16(reply, 2)
        assertEquals(1, (flags ushr 15) and 1) // QR=1
        assertEquals(1, (flags ushr 8) and 1) // RD=1 preserved
        assertEquals(1, (flags ushr 7) and 1) // RA=1
        assertEquals(3, flags and 0x0F) // RCODE=3 (NXDOMAIN)
        assertEquals(1, IpUdpPacket.readUInt16(reply, 4)) // QDCOUNT=1
        assertEquals(0, IpUdpPacket.readUInt16(reply, 6)) // ANCOUNT=0
    }

    @Test
    fun `ignores dns response packets`() {
        val packet = sampleQuery("example.com")
        packet[2] = (packet[2].toInt() or 0x80).toByte() // QR=1
        assertNull(DnsPacketCodec.parseQuery(packet))
    }
}
