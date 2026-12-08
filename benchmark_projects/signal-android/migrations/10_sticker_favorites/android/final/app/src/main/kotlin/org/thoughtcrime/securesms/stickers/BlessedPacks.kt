/* Port of stickers/BlessedPacks (v8.33.2): the packs Signal ships, which are always offered. */
package org.thoughtcrime.securesms.stickers

object BlessedPacks {
    class Pack(val packId: String, val packKey: String)

    val ZOZO = Pack("fb535407d2f6497ec074df8b9c51dd1d", "17e971c134035622781d2ee249e6473b774583750b68c11bb82b7509c68b6dfd")
    val BANDIT = Pack("9acc9e8aba563d26a4994e69263e3b25", "5a6dff3948c28efb9b7aaf93ecc375c69fc316e78077ed26867a14d10a0f6a12")
    val SWOON_HANDS = Pack("e61fa0867031597467ccc036cc65d403", "13ae7b1a7407318280e9b38c1261ded38e0e7138b9f964a6ccbb73e40f737a9b")
    val SWOON_FACES = Pack("cca32f5b905208b7d0f1e17f23fdc185", "8bf8e95f7a45bdeafe0c8f5b002ef01ab95b8f1b5baac4019ccd6b6be0b1837a")
    val DAY_BY_DAY = Pack("cfc50156556893ef9838069d3890fe49", "5f5beab7d382443cb00a1e48eb95297b6b8cadfd0631e5d0d9dc949e6999ff4b")

    private val ALL = listOf(ZOZO, BANDIT, SWOON_HANDS, SWOON_FACES, DAY_BY_DAY)

    @JvmStatic
    fun contains(packId: String): Boolean = ALL.any { it.packId == packId }
}
