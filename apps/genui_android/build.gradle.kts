import app.cash.licensee.LicenseeExtension
import com.android.build.api.dsl.CommonExtension
import org.gradle.testing.jacoco.plugins.JacocoPluginExtension
import org.gradle.testing.jacoco.tasks.JacocoCoverageVerification
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

plugins {
    alias(libs.plugins.android.application) apply false
    alias(libs.plugins.android.library) apply false
    alias(libs.plugins.compose.compiler) apply false
    alias(libs.plugins.dagger.hilt) apply false
    alias(libs.plugins.kotlin.jvm) apply false
    alias(libs.plugins.kotlin.serialization) apply false
    alias(libs.plugins.ksp) apply false
    alias(libs.plugins.licensee) apply false
    alias(libs.plugins.spotless)
}

spotless {
    kotlin {
        target("**/*.kt")
        targetExclude("**/build/**")
        ktlint(libs.versions.ktlint.get())
    }
    kotlinGradle {
        target("**/*.gradle.kts")
        targetExclude("**/build/**")
        ktlint(libs.versions.ktlint.get())
    }
}

val jacocoVersion = libs.versions.jacoco.get()

// Minimum line coverage per module, as a list of (class name filter, ratio).
// Each phase raises the gate of the module it fills.
class CoverageRule(val includes: List<String>, val minimum: Double)

val coverageRules: Map<String, List<CoverageRule>> = mapOf(
    ":agent-api" to listOf(CoverageRule(listOf("*"), 1.0)),
    ":travel-catalog" to listOf(CoverageRule(listOf("*"), 0.8)),
    ":app" to listOf(CoverageRule(listOf("*"), 0.0))
)

// Variant whose unit tests feed the coverage gate; libraries use debug.
val coverageVariants = mapOf(":app" to "developmentDebug")

val coverageExcludes = listOf(
    "**/R.class",
    "**/R\$*.class",
    "**/BuildConfig.class",
    "**/MainActivity*",
    "**/ui/theme/**",
    "**/ComposableSingletons*",
    "**/Hilt_*",
    "**/*_HiltModules*",
    "**/*_Factory*",
    "**/*_MembersInjector*",
    "**/*_GeneratedInjector*",
    "**/Dagger*",
    "dagger/hilt/**",
    "hilt_aggregated_deps/**"
)

fun Project.registerCoverageVerification(classDirectories: FileCollection, executionData: FileCollection) {
    val modulePath = path
    // The JVM jacoco plugin already registers the task; Android modules do not.
    tasks.maybeCreate("jacocoTestCoverageVerification", JacocoCoverageVerification::class.java).apply {
        group = "verification"
        description = "Checks the line coverage gate of $modulePath."
        this.classDirectories.setFrom(classDirectories.asFileTree.matching { exclude(coverageExcludes) })
        this.executionData.setFrom(executionData)
        violationRules {
            for (rule in coverageRules.getValue(modulePath)) {
                rule {
                    includes = rule.includes
                    limit {
                        counter = "LINE"
                        value = "COVEREDRATIO"
                        minimum = rule.minimum.toBigDecimal()
                    }
                }
            }
        }
    }
}

fun Project.configureAndroid() {
    extensions.configure<CommonExtension>("android") {
        // Compose 1.13 needs the 37.1 platform; targetSdk stays 37.
        compileSdk { version = release(37) { minorApiLevel = 1 } }
        defaultConfig.minSdk = 24
        compileOptions.sourceCompatibility = JavaVersion.VERSION_17
        compileOptions.targetCompatibility = JavaVersion.VERSION_17
        lint.warningsAsErrors = true
        lint.abortOnError = true
        testOptions.unitTests.isIncludeAndroidResources = true
        buildTypes.getByName("debug").enableUnitTestCoverage = true
    }
    afterEvaluate {
        val variant = coverageVariants[path] ?: "debug"
        val capitalized = variant.replaceFirstChar { it.uppercase() }
        val compileTask = tasks.named<KotlinCompile>("compile${capitalized}Kotlin")
        registerCoverageVerification(
            classDirectories = files(compileTask.flatMap { it.destinationDirectory }),
            executionData = layout.buildDirectory.asFileTree.matching {
                include("outputs/unit_test_code_coverage/${variant}UnitTest/*.exec")
            }
        )
        tasks.named("jacocoTestCoverageVerification") {
            dependsOn("test${capitalized}UnitTest")
        }
    }
}

subprojects {
    apply(plugin = "jacoco")
    extensions.configure<JacocoPluginExtension> { toolVersion = jacocoVersion }

    pluginManager.withPlugin("com.android.application") { configureAndroid() }
    pluginManager.withPlugin("com.android.library") { configureAndroid() }

    pluginManager.withPlugin("org.jetbrains.kotlin.jvm") {
        extensions.configure<JavaPluginExtension> {
            sourceCompatibility = JavaVersion.VERSION_17
            targetCompatibility = JavaVersion.VERSION_17
        }
        afterEvaluate {
            val sourceSets = extensions.getByType<SourceSetContainer>()
            registerCoverageVerification(
                classDirectories = sourceSets.getByName("main").output,
                executionData = files(
                    tasks.named("test").map {
                        it.extensions.getByType<JacocoTaskExtension>().destinationFile
                    }
                )
            )
            tasks.named("jacocoTestCoverageVerification") { dependsOn("test") }
        }
    }

    pluginManager.withPlugin("app.cash.licensee") {
        extensions.configure<LicenseeExtension> {
            allow("MIT")
            allow("BSD-2-Clause")
            allow("BSD-3-Clause")
            allow("Apache-2.0")
            allow("ISC")
            // slf4j-api (a Ktor dependency) names its MIT licence by URL only.
            allowUrl("https://opensource.org/license/mit")
            // Konfetti (ISC) names its licence by URL only.
            allowUrl("https://github.com/DanielMartinus/Konfetti/blob/main/LICENSE")
        }
    }

    tasks.withType<KotlinCompile>().configureEach {
        compilerOptions {
            allWarningsAsErrors.set(true)
            jvmTarget.set(JvmTarget.JVM_17)
        }
    }

    tasks.withType<Test>().configureEach {
        // Robolectric loads classes through its own class loader; without this their coverage is lost.
        extensions.findByType<JacocoTaskExtension>()?.apply {
            isIncludeNoLocationClasses = true
            excludes = listOf("jdk.internal.*")
        }
        testLogging {
            events("failed")
            exceptionFormat = org.gradle.api.tasks.testing.logging.TestExceptionFormat.FULL
        }
    }
}
