package evaluator.pagesbase

import android.os.Bundle
import android.view.View
import android.widget.Button
import android.widget.LinearLayout
import android.view.Window
import androidx.activity.ComponentActivity
import org.wordpress.android.ui.pages.PagesActivity

class PagesBaseOwnerActivity : ComponentActivity() {
    var commonEntryClicked = false
    private lateinit var legacyOwner: PagesActivity
    private lateinit var surfaceView: View

    override fun onCreate(savedInstanceState: Bundle?) {
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        super.onCreate(savedInstanceState)
        legacyOwner = PagesActivity().also { it.performCreate() }
        surfaceView = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; fitsSystemWindows = true; contentDescription = "legacy_pages"
            addView(Button(this@PagesBaseOwnerActivity).apply {
                text = "Open pages"; contentDescription = "open-pages"
                setOnClickListener { dispatchOpenPages(); commonEntryClicked = true }
            })
        }
        setContentView(surfaceView)
        current = this
    }

    override fun onDestroy() {
        if (current === this) current = null
        super.onDestroy()
    }

    fun dispatchOpenPages() = legacyOwner.performNewIntent(legacyOwner.intent)
    val surface: String get() = surfaceView.contentDescription.toString()
    val legacyContentView: String get() = legacyOwner.lastContentView.toString()

    companion object {
        @Volatile var current: PagesBaseOwnerActivity? = null
    }
}
