/// Canonical weekday IDs and display names used across routes and customer forms.
class WeekdayConstants {
  WeekdayConstants._();

  static const Map<String, String> idToName = {
    'w-1': 'Monday',
    'w-2': 'Tuesday',
    'w-3': 'Wednesday',
    'w-4': 'Thursday',
    'w-5': 'Friday',
    'w-6': 'Saturday',
    'w-7': 'Sunday',
  };

  static const Map<String, String> nameToId = {
    'monday': 'w-1',
    'tuesday': 'w-2',
    'wednesday': 'w-3',
    'thursday': 'w-4',
    'friday': 'w-5',
    'saturday': 'w-6',
    'sunday': 'w-7',
  };

  static String nameForId(String weekdayId) => idToName[weekdayId] ?? weekdayId;

  static String idForName(String name) =>
      nameToId[name.toLowerCase()] ?? 'w-1';
}
