#include "frames.h"

#include <QEvent>
#include <private/qquickitem_p.h>
#include <private/qquickwindow_p.h>

// a card lit, a page shown, a glass made: after any of these qt walks every item there is before
// the frame, looking for native windows inside the scene to put in order. there are none, and with
// all pages kept that was 10 to 15 ms of the 16 on the tv box, on just about every key.
// the walk is asked for by a flag and done after the frame's polishing: an item polished last clears it
namespace {
class LastPolished : public QQuickItem
{
public:
    using QQuickItem::QQuickItem;
    void updatePolish() override { QQuickWindowPrivate::get(window())->needsChildWindowStackingOrderUpdate = false; }
};

class FrameStart : public QObject
{
public:
    explicit FrameStart(QQuickWindow *w) : QObject(w), m_window(w), m_last(new LastPolished(w->contentItem())) { }
    bool eventFilter(QObject *o, QEvent *e) override
    {
        if (o != m_window || e->type() != QEvent::UpdateRequest)
            return false;
        auto *w = QQuickWindowPrivate::get(m_window);
        auto *last = QQuickItemPrivate::get(m_last);
        if (last->polishScheduled)
            return false;
        // taken from the end, so the front is last. polish() would ask for another frame, for ever
        last->polishScheduled = true;
        w->itemsToPolish.prepend(m_last);
        static_cast<QObject *>(m_window)->event(e);
        // no frame after all (the window's hidden): a list that isn't empty would keep the next one from starting
        if (w->itemsToPolish.removeOne(m_last))
            last->polishScheduled = false;
        return true;
    }

private:
    QQuickWindow *m_window;
    QQuickItem *m_last;
};
}

void skipWindowSorting(QQuickWindow *window)
{
    window->installEventFilter(new FrameStart(window));
}
