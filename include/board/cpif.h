/*
 * The modem's packets on a Samsung Shannon (S5300) modem over cpif/PCIe -- the husky (Pixel 8 Pro)
 * counterpart of board/ipa.h (Qualcomm IPA/QMAP).
 *
 * The cpif link (google-modules/radio/samsung/s5300, s51xx_pcie.c + link_device_memory*.c) carries
 * IP packets in its net channels, framed with the cpif net header (not QMAP). hakios_cpif.c moves them
 * between the cp_rmem shared memory and the Ethernet-looking interface cell.c stands on en1.
 *
 * Board facts (husky DTBO, identical to akita on zuma): cp_rmem 0xea400000 (12 MB), cp_msi_rmem
 * 0xf6200000 (1 page), cp_rmem_1 0xe8000000 (32 MB packet processor), modem 144d:a5a5 on PCIe ch0,
 * doorbell 0x14e60000.
 */
#ifndef _SYS_HAKIOS_CPIF_H_
#define _SYS_HAKIOS_CPIF_H_

#ifdef KERNEL
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>

bool hakios_cpif_data_setup(void);
bool hakios_cpif_data_ready(void);
void hakios_cpif_data_stop(bool leaving);
/* One IP packet to the modem on the net channel. Copied. False if dropped. */
bool hakios_cpif_transmit(uint8_t mux, const void *packet, size_t length);
/* Packets from the modem: `receive` called for each, from the caller's thread. Returns the count. */
unsigned hakios_cpif_poll(void (*receive)(uint8_t mux, const uint8_t *packet, size_t length));
void hakios_cpif_status(char *to, size_t size);

#endif /* KERNEL */
#endif /* _SYS_HAKIOS_CPIF_H_ */
