// Wayland windows spawn with no activity assignment (= visible on all
// activities). Bind unassigned new normal windows to the current activity.
// Windows explicitly set to "All Activities" later are not touched — this
// only runs once, at window creation.
// herdr and T3 Code are one shared window each: leave them on all activities.
var shared = ["herdr-app", "com.t3tools.T3Code"];
workspace.windowAdded.connect(function (w) {
    if (w.normalWindow && w.activities.length === 0
        && shared.indexOf(String(w.resourceClass)) === -1) {
        w.activities = [workspace.currentActivity];
    }
});
