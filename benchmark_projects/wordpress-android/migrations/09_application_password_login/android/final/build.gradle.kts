plugins { id("com.android.application") version "8.13.2" }
android {
  namespace = "org.wordpress.benchmark.wpap.finalapp"
  compileSdk = 37
  defaultConfig { applicationId = "org.wordpress.benchmark.wpap.finalapp"; minSdk = 23; targetSdk = 37; versionCode = 26000; versionName = "26.0-09_application_password_login-final"; testApplicationId = "org.wordpress.benchmark.wpap.finalapp.test"; testInstrumentationRunner = "evaluator.wordpress.SemanticInstrumentation" }
  sourceSets.getByName("androidTest") { java.srcDirs("../evaluator/src/androidTest/java") }
  compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
}
