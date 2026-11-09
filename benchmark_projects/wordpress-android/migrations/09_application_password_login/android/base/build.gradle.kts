plugins { id("com.android.application") version "8.13.2" }
android {
  namespace = "org.wordpress.benchmark.wpap.base"
  compileSdk = 37
  defaultConfig { applicationId = "org.wordpress.benchmark.wpap.base"; minSdk = 23; targetSdk = 37; versionCode = 25900; versionName = "25.9-09_application_password_login-base"; testApplicationId = "org.wordpress.benchmark.wpap.base.test"; testInstrumentationRunner = "evaluator.wordpress.SemanticInstrumentation" }
  sourceSets.getByName("androidTest") { java.srcDirs("../evaluator/src/androidTest/java") }
  compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
}
