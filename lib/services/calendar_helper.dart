import 'package:add_2_calendar/add_2_calendar.dart';

class CalendarHelper {
  static void addTripToCalendar({
    required String title,
    String? description,
    String? location,
    required DateTime start,
    required DateTime end,
  }) {
    final event = Event(
      title: title,
      description: description,
      location: location,
      startDate: start,
      endDate: end,
    );

    Add2Calendar.addEvent2Cal(event);
  }
}
