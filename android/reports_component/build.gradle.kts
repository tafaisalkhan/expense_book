plugins {
    id("com.android.dynamic-feature")
}

android {
    namespace = "com.myexpense.book.reports_component"
    compileSdk = 37
    defaultConfig { minSdk = 24 }
}

dependencies {
    implementation(project(":app"))
}
