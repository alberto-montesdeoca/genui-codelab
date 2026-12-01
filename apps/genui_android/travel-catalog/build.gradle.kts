plugins {
    alias(libs.plugins.android.library)
    alias(libs.plugins.compose.compiler)
    alias(libs.plugins.licensee)
}

android {
    namespace = "com.verygoodventures.genui.travel"
    buildFeatures.compose = true
}

dependencies {
    implementation(platform(libs.androidx.compose.bom))
    api(libs.androidx.a2ui.compose.runtime)
    api(libs.androidx.a2ui.compose.ui)
    api(libs.androidx.a2ui.model)
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.compose.material3)

    testImplementation(libs.junit)
}
