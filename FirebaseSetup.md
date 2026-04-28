# Firebase setup para Dentista

La app ya tiene el código preparado para usar Firebase Auth y Cloud Firestore. Para activar la nube:

1. Crea un proyecto en Firebase.
2. Registra una app iOS con bundle ID `Misericordia.Dentista`.
3. Descarga `GoogleService-Info.plist` y colócalo dentro de la carpeta `Dentista/`.
4. En Firebase Authentication, activa Email/Password.
5. En Firestore, crea la base de datos y publica las reglas de `firebase/firestore.rules`.
6. Para usuarios de clínica, usa el panel de Firebase Admin SDK o Cloud Functions para asignar el custom claim `admin: true`.

Mientras no exista `GoogleService-Info.plist`, la app sigue funcionando en modo local.

## Colecciones usadas

- `appointments`: reservas, pagos reportados y solicitudes de reagenda.
- `blockedTimes`: horarios bloqueados por la clínica.
- `clinicalRecords`: fichas clínicas por paciente.
- `messages`: mensajes internos entre paciente y clínica.

## Pagos online

La app queda lista con un enlace de pago configurable en `ClinicData.paymentURLString`. Cámbialo por el link real de la clínica, por ejemplo una pasarela, Yape empresa, Plin empresa o página propia de pagos. El paciente registra el código de operación y la clínica lo valida desde el panel.
