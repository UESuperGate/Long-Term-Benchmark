package org.signal.benchmark.registration
import android.widget.*
import evaluator.harness.NativeUi
import kotlinx.coroutines.*
import org.signal.registration.*
import org.signal.registration.screens.signalloginpayment.*
class RegistrationPage {
  val vm=SignalLoginPaymentViewModel(RegistrationRepository()) {}
  var state=SignalLoginPaymentState(formattedPrice="$1.99")
  @Volatile var lastCallback=""
  init {
    val activity=requireNotNull(NativeUi.activity);val scope=CoroutineScope(SupervisorJob()+Dispatchers.Default)
    val ready=java.util.concurrent.CountDownLatch(1)
    activity.runOnUiThread {
      val root=LinearLayout(activity).apply { orientation=LinearLayout.VERTICAL;setPadding(24,100,24,24) }
      val status=TextView(activity).apply { text="Signal login" };root.addView(status)
      fun button(id:String,title:String,event:SignalLoginPaymentScreenEvents) {
        root.addView(Button(activity).apply { text=title;contentDescription=id;setOnClickListener { scope.launch { vm.applyEvent(state,event,{}, { state=it }); activity.runOnUiThread { status.text=state.toString() };lastCallback=id } } })
      }
      button("open-registration","Open login",SignalLoginPaymentScreenEvents.Initialize)
      button("continue-purchase","Continue",SignalLoginPaymentScreenEvents.ContinueClicked)
      activity.setContentView(root);ready.countDown()
    };check(ready.await(5,java.util.concurrent.TimeUnit.SECONDS))
  }
}
