package org.wikipedia.games.onthisday

import org.wikipedia.sdk.OnThisDayEventModel
import org.wikipedia.sdk.OnThisDayPageModel

object OnThisDay {
    data class Event(
        val text: String = "",
        val year: Int = 0,
        val pages: List<OnThisDayPageModel> = emptyList()
    )

    fun fromModel(model: OnThisDayEventModel): Event = Event(
        text = model.text,
        year = model.year,
        pages = model.pages
    )
}
