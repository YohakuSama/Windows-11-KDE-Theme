// Mock DaysModel: no calendar events.
import QtQuick

QtObject {
    signal agendaUpdated(date updatedDate)
    signal dataChanged()
    signal modelReset()
    property var events: []
    function setPluginsManager(manager) {}
    function eventsForDate(date) { return events; }
}
