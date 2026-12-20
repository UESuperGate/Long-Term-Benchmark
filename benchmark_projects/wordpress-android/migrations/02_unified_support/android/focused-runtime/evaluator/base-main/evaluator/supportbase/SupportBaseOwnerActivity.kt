package evaluator.supportbase

import android.os.Bundle
import android.view.View
import android.view.Window
import android.widget.Button
import android.widget.LinearLayout
import androidx.activity.ComponentActivity
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import org.wordpress.android.support.main.ui.SupportViewModel

class SupportBaseOwnerActivity : ComponentActivity() {
    var commonEntryClicked = false
    private lateinit var surfaceView: View
    internal val viewModel: SupportViewModel by lazy {
        ViewModelProvider(this, requireNotNull(SupportBaseOwnerDependencies.factory))[SupportViewModel::class.java]
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        requestWindowFeature(Window.FEATURE_NO_TITLE)
        super.onCreate(savedInstanceState)
        surfaceView = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; fitsSystemWindows = true; contentDescription = "legacy_support"
            addView(Button(this@SupportBaseOwnerActivity).apply {
                text = "Open support"; contentDescription = "open-support"
                setOnClickListener { viewModel.init(); commonEntryClicked = true }
            })
        }
        setContentView(surfaceView)
        viewModel.init()
        current = this
    }

    override fun onDestroy() {
        if (current === this) current = null
        super.onDestroy()
    }

    internal val surface: String get() = surfaceView.contentDescription.toString()

    companion object {
        @Volatile internal var current: SupportBaseOwnerActivity? = null
    }
}

internal object SupportBaseOwnerDependencies {
    @Volatile var factory: ViewModelProvider.Factory? = null
}
