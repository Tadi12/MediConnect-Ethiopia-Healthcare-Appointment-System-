import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/core/utils/ethiopian_calendar.dart';

void main() {
  test('EthiopianDate formats months in en, am, om, and ti', () {
    const ec = EthiopianDate(year: 2019, month: 4, day: 8);

    expect(ec.format(), 'Tahsas 8, 2019');
    expect(ec.format(amharic: true), 'ታኅሣሥ 8, 2019');
    expect(ec.format(languageCode: 'om'), 'Muddee 8, 2019');
    expect(ec.format(languageCode: 'ti'), 'ታሕሳስ 8, 2019');
  });
}
