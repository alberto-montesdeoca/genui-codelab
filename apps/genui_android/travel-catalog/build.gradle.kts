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
    implementation(libs.androidx.compose.material.icons.core)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.material3.a2ui)
    implementation(libs.androidx.compose.ui)
    implementation(libs.konfetti.compose)

    debugImplementation(libs.androidx.compose.ui.test.manifest)

    testImplementation(libs.androidx.compose.ui.test.junit4)
    testImplementation(libs.junit)
    testImplementation(libs.kotlinx.coroutines.core)
    testImplementation(libs.kotlinx.serialization.json)
    testImplementation(libs.robolectric)
}
