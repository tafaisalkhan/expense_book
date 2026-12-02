plugins {
    id("com.android.dynamic-feature")
}

android {
    namespace = "com.myexpense.book.receipt_ocr_component"
    compileSdk = 37
    defaultConfig { minSdk = 24 }
}

dependencies {
    implementation(project(":app"))
}
