#pragma once

class QQuickWindow;

// the scene holds no native windows: spares every frame the search for them
void skipWindowSorting(QQuickWindow *window);
