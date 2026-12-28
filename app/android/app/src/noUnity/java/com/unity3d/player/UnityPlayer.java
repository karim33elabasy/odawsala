package com.unity3d.player;

import android.content.Context;
import android.widget.FrameLayout;

/**
 * Stand-in for Unity's own class, compiled only when no Unity export is present
 * (see app/build.gradle.kts). flutter_embed_unity loads this class as soon as the
 * app starts, so without it a build that has no 3D view would crash on launch.
 */
public abstract class UnityPlayer {
    protected UnityPlayer() {
        throw new IllegalStateException("This build does not include Unity");
    }

    public static void UnitySendMessage(String object, String method, String message) {}

    public Context getContext() {
        return null;
    }

    public FrameLayout getFrameLayout() {
        return null;
    }

    public void windowFocusChanged(boolean hasFocus) {}

    public void pause() {}

    public void resume() {}

    public void destroy() {}
}
