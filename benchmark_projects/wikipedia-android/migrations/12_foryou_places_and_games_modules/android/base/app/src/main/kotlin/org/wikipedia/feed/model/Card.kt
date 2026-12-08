package org.wikipedia.feed.model

import org.wikipedia.page.PageTitle

abstract class Card {
    open fun dismissHashCode(): Int = javaClass.simpleName.hashCode()
    open val hideKey: String get() = "${javaClass.simpleName}:${dismissHashCode()}"
}

abstract class ForYouCard : Card()

class EmptyForYouCard : ForYouCard()

class BasedOnInterestCard(
    val title: PageTitle,
    val interestTopicId: String? = null
) : ForYouCard() {
    override val hideKey: String get() = "BasedOnInterestCard:${title.text}"
}

class BecauseYouReadCard(
    val title: PageTitle,
    val sourceTitle: String
) : ForYouCard() {
    override val hideKey: String get() = "BecauseYouReadCard:${title.text}"
}

class ContinueReadingCard(
    val title: PageTitle,
    val source: String
) : ForYouCard() {
    override val hideKey: String get() = "ContinueReadingCard:${title.text}"
}
