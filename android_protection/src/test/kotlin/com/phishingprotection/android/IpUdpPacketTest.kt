package com.phishingprotection.android

import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class IpUdpPacketTest {
    @Test
    fun `parses valid ipv4 udp dns packet and builds valid checksummed reply`() {
        val dnsQuery = byteArrayOf(
            0x12, 0x34, // Tx ID
            0x01, 0x00, // Standard query
            0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
            0x07, 'e'.code.toByte(), 'x'.code.toByte(), 'a'.code.toByte(), 'm'.code.toByte(),
            'p'.code.toByte(), 'l'.code.toByte(), 'e'.code.toByte(),
            0x03, 'c'.code.toByte(), 'o'.code.toByte(), 'm'.code.toByte(),
            0x00,
            0x00, 0x01, 0x00, 0x01,
        )

        val request = ParsedUdpPacket(
            srcIp = byteArrayOf(10, 120, 0, 1),
            dstIp = byteArrayOf(10, 120, 0, 2),
            srcPort = 54321,
            dstPort = 53,
            payload = dnsQuery,
        )

        // Build forward packet (swapped back once to test roundtrip)
        val packetBytes = IpUdpPacket.buildIpv4UdpReply(
            request = ParsedUdpPacket(
                srcIp = request.dstIp,
                dstIp = request.srcIp,
                srcPort = request.dstPort,
                dstPort = request.srcPort,
                payload = ByteArray(0),
            ),
            replyPayload = dnsQuery,
            packetId = 42,
        )

        val parsed = IpUdpPacket.parseIpv4Udp(packetBytes, packetBytes.size)
        assertNotNull(parsed)
        assertContentEquals(request.srcIp, parsed.srcIp)
        assertContentEquals(request.dstIp, parsed.dstIp)
        assertEquals(54321, parsed.srcPort)
        assertEquals(53, parsed.dstPort)
        assertContentEquals(dnsQuery, parsed.payload)

        // IPv4 header checksum over reply header should equal 0
        assertEquals(0, IpUdpPacket.onesComplementChecksum(packetBytes, 0, 20))

        // Build DNS reply packet and verify src/dst swap + valid checksum
        val reply = IpUdpPacket.buildIpv4UdpReply(parsed, dnsQuery, packetId = 7)
        val parsedReply = IpUdpPacket.parseIpv4Udp(reply)
        assertNotNull(parsedReply)
        assertContentEquals(byteArrayOf(10, 120, 0, 2), parsedReply.srcIp)
        assertContentEquals(byteArrayOf(10, 120, 0, 1), parsedReply.dstIp)
        assertEquals(53, parsedReply.srcPort)
        assertEquals(54321, parsedReply.dstPort)
        assertEquals(0, IpUdpPacket.onesComplementChecksum(reply, 0, 20))
        assertTrue(IpUdpPacket.readUInt16(reply, 26) != 0)
    }

    @Test
    fun `rejects non-ipv4 or non-udp packets`() {
        val ipv6 = ByteArray(40)
        ipv6[0] = 0x60 // version 6
        assertNull(IpUdpPacket.parseIpv4Udp(ipv6))

        val tcp = ByteArray(40)
        tcp[0] = 0x45
        tcp[3] = 40
        tcp[9] = 6 // TCP
        assertNull(IpUdpPacket.parseIpv4Udp(tcp))
    }
}
