plugins { id("com.android.application") version "8.13.2" }
android {
  namespace = "org.wordpress.benchmark.wpnt.finalapp"
  compileSdk = 37
  defaultConfig { applicationId = "org.wordpress.benchmark.wpnt.finalapp"; minSdk = 23; targetSdk = 37; versionCode = 24400; versionName = "24.4-08_rich_notifications-final"; testApplicationId = "org.wordpress.benchmark.wpnt.finalapp.test"; testInstrumentationRunner = "evaluator.wordpress.SemanticInstrumentation" }
  sourceSets.getByName("androidTest") { java.srcDirs("../evaluator/src/androidTest/java") }
  compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
}
