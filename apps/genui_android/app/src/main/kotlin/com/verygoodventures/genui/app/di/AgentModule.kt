package com.verygoodventures.genui.app.di

import android.content.Context
import com.verygoodventures.genui.agentapi.AgentClient
import com.verygoodventures.genui.app.BuildConfig
import com.verygoodventures.genui.app.a2ui.UrlOpener
import com.verygoodventures.genui.app.agentClientFor
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import javax.inject.Singleton

@Module
@InstallIn(SingletonComponent::class)
object AgentModule {
    @Provides
    @Singleton
    fun agentClient(): AgentClient = agentClientFor(BuildConfig.API_BASE_URL, BuildConfig.ALLOW_INSECURE)

    @Provides
    @Singleton
    fun urlOpener(@ApplicationContext context: Context): UrlOpener = UrlOpener.customTabs(context)
}
