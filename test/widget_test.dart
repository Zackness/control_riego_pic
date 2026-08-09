import 'package:flutter_test/flutter_test.dart';

import 'package:control_riego_pic/protocolo_pic.dart';

void main() {
  test('parser lee T/H/N y estados L/V', () {
    final parser = ParserBluetoothPic();
    parser.alimentar('T025H180N012L'.codeUnits);
    final l = parser.actual;
    expect(l.temperatura, 25);
    expect(l.humedad, 180);
    expect(l.nivelCm, 12);
    expect(l.estadoTanque, 'L');

    parser.alimentar('V'.codeUnits);
    expect(parser.actual.estadoTanque, 'V');
  });

  test('comandos de bomba', () {
    expect(ProtocoloPic.cmdLlenar, 'B');
    expect(ProtocoloPic.cmdVaciar, 'A');
  });
}
