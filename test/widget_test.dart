import 'package:flutter_test/flutter_test.dart';

import 'package:control_riego_pic/protocolo_pic.dart';

void main() {
  test('Proyecto-3: T + H letra + N + #', () {
    final parser = ParserBluetoothPic();
    final l = parser.alimentar('T025HPN012#'.codeUnits);
    expect(l?.temperatura, 25);
    expect(l?.humedadCodigo, 'P');
    expect(l?.humedadTexto, 'Baja');
    expect(l?.nivelCm, 12);
  });

  test('humedad M y O', () {
    final parser = ParserBluetoothPic();
    parser.alimentar('HM#'.codeUnits);
    expect(parser.actual.humedadCodigo, 'M');
    expect(parser.actual.humedadTexto, 'Media');
    parser.alimentar('HO#'.codeUnits);
    expect(parser.actual.humedadCodigo, 'O');
    expect(parser.actual.humedadTexto, 'Alta');
  });

  test('umbral tanque 20 cm', () {
    expect(ProtocoloPic.umbralNivelCm, 20);
    expect(const LecturaSensores(nivelCm: 20).puedeLlenar, isTrue);
    expect(const LecturaSensores(nivelCm: 21).puedeLlenar, isFalse);
  });

  test('cm manda sobre V viejo', () {
    expect(
      const LecturaSensores(estadoRiego: 'V', nivelCm: 10).puedeLlenar,
      isTrue,
    );
  });

  test('comandos B y A', () {
    expect(ProtocoloPic.cmdComenzar, 'B');
    expect(ProtocoloPic.cmdDetener, 'A');
  });
}
