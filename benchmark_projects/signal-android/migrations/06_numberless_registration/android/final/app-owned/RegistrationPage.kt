package org.signal.benchmark.registration
import android.widget.*
import android.text.Editable
import android.text.TextWatcher
import evaluator.harness.NativeUi
import kotlinx.coroutines.*
import kotlinx.coroutines.flow.MutableStateFlow
import org.signal.registration.*
import org.signal.registration.screens.signalloginpayment.*
import org.signal.registration.screens.signallogincredentials.*
import org.signal.registration.screens.signallogininfo.*
import org.signal.registration.screens.addusername.*

/** Visible page owns all user-event dispatch. External providers may deliver asynchronous results. */
class RegistrationPage private constructor() {
  private val activity = requireNotNull(NativeUi.activity)
  private val scope = CoroutineScope(SupervisorJob()+Dispatchers.Default)
  private lateinit var summary: TextView
  private lateinit var panel: LinearLayout
  val paymentHistory = mutableListOf<SignalLoginPaymentState>()
  var paymentState = SignalLoginPaymentState()
  var usernameState = AddUsernameState()
  var manualState = SignalLoginCredentialEntryState()
  var infoState = SignalLoginInfoState()
  var initializeOnOpen = false
  var payment: SignalLoginPaymentViewModel? = null
  var username: AddUsernameViewModel? = null
  var manual: SignalLoginManualSaveConfirmationViewModel? = null
  var info: SignalLoginInfoViewModel? = null
  var parent = RegistrationFlowState()
  var events: MutableList<RegistrationFlowEvent> = mutableListOf()
  var discriminatorField: EditText? = null
  @Volatile var lastCallback = ""
  companion object {
    lateinit var current: RegistrationPage
    fun payment(repository: RegistrationRepository, events: MutableList<RegistrationFlowEvent>): SignalLoginPaymentViewModel {
      current = RegistrationPage(); current.events = events
      current.payment = SignalLoginPaymentViewModel(repository) { events += it }; current.mount("Payment")
      return requireNotNull(current.payment)
    }
    fun username(repository: RegistrationRepository): AddUsernameViewModel {
      current = RegistrationPage(); current.username = AddUsernameViewModel(repository) { current.events += it }; current.mount("Username")
      return requireNotNull(current.username)
    }
    fun manual(parent: RegistrationFlowState): SignalLoginManualSaveConfirmationViewModel {
      current = RegistrationPage(); current.parent = parent
      current.manual = SignalLoginManualSaveConfirmationViewModel(MutableStateFlow(parent)) { current.events += it }; current.mount("Verify saved login")
      return requireNotNull(current.manual)
    }
    fun info(repository: RegistrationRepository, parent: RegistrationFlowState, events: MutableList<RegistrationFlowEvent>): SignalLoginInfoViewModel {
      current = RegistrationPage(); current.parent=parent; current.events=events
      current.info=SignalLoginInfoViewModel(repository,MutableStateFlow(parent),{ events += it },true); current.mount("Save login")
      return requireNotNull(current.info)
    }
  }
  private suspend fun paymentEvent(event: SignalLoginPaymentScreenEvents) { payment?.applyEvent(paymentState,event,{ events += it },{ paymentState=it;paymentHistory+=it;render() }) }
  suspend fun purchaseResult(result: org.signal.core.util.billing.OneTimePurchaseResult) { paymentEvent(SignalLoginPaymentScreenEvents.PurchaseFlowCompleted(result)) }
  suspend fun foreground() { paymentEvent(SignalLoginPaymentScreenEvents.Foregrounded) }
  suspend fun saveCompleted(result: org.signal.passwordmanager.CredentialManagerResult) { infoEvent(SignalLoginInfoScreenEvents.SaveToPasswordManagerCompleted(result)) }
  suspend fun credentialRetrieved(value: org.signal.passwordmanager.UsernamePasswordCredential) { infoEvent(SignalLoginInfoScreenEvents.SavedCredentialRetrieved(value)) }
  private suspend fun infoEvent(event: SignalLoginInfoScreenEvents) { info?.applyEvent(infoState,event,{ events += it },{ infoState=it; render() }) }
  private fun control(id: String,title: String,action: suspend () -> Unit) {
    panel.addView(Button(activity).apply { text=title;contentDescription=id;setOnClickListener { scope.launch { action();render();lastCallback=id } } })
  }
  private fun mount(title: String) {
    val ready=java.util.concurrent.CountDownLatch(1)
    activity.runOnUiThread {
      panel=LinearLayout(activity).apply { orientation=LinearLayout.VERTICAL;setPadding(24,100,24,24) }
      summary=TextView(activity).apply { text=title }; panel.addView(summary)
      control("open-registration","Open $title") {
        if (initializeOnOpen) paymentEvent(SignalLoginPaymentScreenEvents.Initialize)
        if (username != null && usernameState.showDiscriminator) activity.runOnUiThread { mountDiscriminator() }
      }
      if (payment != null) control("continue-purchase","Continue") { paymentEvent(SignalLoginPaymentScreenEvents.ContinueClicked) }
      if (manual != null) control("verify-manual","Verify saved login") { manual?.applyEvent(manualState,SignalLoginCredentialEntryScreenEvents.NextClicked,parent,{ events += it },{ manualState=it }) }
      if (username != null) control("skip-username","Skip username") { username?.applyEvent(usernameState,AddUsernameScreenEvents.SkipClicked,{ events += it },{ usernameState=it }) }
      if (info != null) {
        control("save-password","Save to password manager") { infoEvent(SignalLoginInfoScreenEvents.SaveToPasswordManagerClicked) }
        control("confirm-saved","Continue after saving") { infoEvent(SignalLoginInfoScreenEvents.ConfirmSavedContinueClicked) }
      }
      activity.setContentView(panel);ready.countDown()
    }
    check(ready.await(5,java.util.concurrent.TimeUnit.SECONDS))
  }
  private fun mountDiscriminator() {
    if (discriminatorField != null) return
    discriminatorField=EditText(activity).apply {
      contentDescription="discriminator";setSingleLine(true);setText(usernameState.discriminator)
      addTextChangedListener(object: TextWatcher {
        override fun beforeTextChanged(s:CharSequence?,start:Int,count:Int,after:Int) {}
        override fun onTextChanged(s:CharSequence?,start:Int,before:Int,count:Int) {}
        override fun afterTextChanged(value:Editable?) { scope.launch { username?.applyEvent(usernameState,AddUsernameScreenEvents.DiscriminatorChanged(value.toString()),{ events += it },{ usernameState=it });render();lastCallback="discriminator" } }
      })
    };panel.addView(discriminatorField)
  }
  fun render() { activity.runOnUiThread { summary.text=when { payment!=null->paymentState.toString();manual!=null->manualState.toString();username!=null->usernameState.toString();else->infoState.toString() } } }
}
