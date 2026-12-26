# App Store Connect: what to enter for Hit Happens 2.1.0

Go from top to bottom: the sections follow the pages of App Store Connect. Copy the grey blocks as they are. Limits are Apple's, in characters. App ID `6670711255`, bundle ID `com.hit.happens.app.id`, widget `com.hit.happens.app.id.widget`.

## Checklist

- [ ] Find out why the app is not on sale: on 26 December 2026 its [store page](https://apps.apple.com/pt/app/hit-happens/id6670711255) did not exist (error 404)
- [ ] Add a privacy manifest (`PrivacyInfo.xcprivacy`) to the app and to the widget. There is none, the app uses `UserDefaults`, and Apple can refuse the upload without it
- [ ] Publish the [privacy policy](PrivacyPolicy.md) at the address in section 2, which does not exist yet
- [ ] App Information: name, subtitle, category, age rating (section 1)
- [ ] App Privacy: policy address and answers (section 2)
- [ ] Price and countries (section 3)
- [ ] Texts and screenshots in English and Spanish (section 4). Have a native speaker read the Spanish ones
- [ ] Upload a signed build with the widget and select it (section 5)
- [ ] Submit for review

## 1. App Information

| Field | English (U.S.) | Spanish (Spain) |
|---|---|---|
| Name (30) | `Hit Happens` | `Hit Happens` |
| Subtitle (30) | `Count and track life events` | `Cuenta lo que pasa en tu vida` |

| Field | Enter |
|---|---|
| Category | Lifestyle, then Productivity |
| Content rights | No third-party content |
| Age rating | "None" or "No" to every question. Expected result: the lowest rating |

## 2. App Privacy

**Privacy policy URL**, the same for both languages. Not published yet:

```
https://ricardopsantos.org/hit-happens/privacy
```

**Do you or your third-party partners collect data from this app?** No. The store then shows "Data Not Collected". Events, notes and places stay on the device and in the user's own private iCloud, which the developer cannot see. Change this if Firebase is ever turned on in the store build.

## 3. Pricing and Availability

| Field | Enter |
|---|---|
| Price | Your choice; the texts do not mention a price |
| Countries | Your choice |

## 4. Version 2.1.0

The app is for iPhone only, so no iPad screenshots are needed.

### English (U.S.)

**Promotional text** (limit 170)

```
New: log an event from a widget, Siri or Control Center, see how often things really happen, and get a reminder when one is taking longer than usual.
```

**Description** (limit 4000)

```
When did you last go to the gym? How many books did you read this year? Hit Happens counts the things that happen in your life, one tap at a time.

Create a tracker for anything: coffees, concerts, workouts, haircuts, headaches. When it happens, tap the counter. The date is saved for you, and the place too, if you want it.

LOG IT IN A SECOND

• Tap the counter in the app
• Use a widget on the Home Screen or Lock Screen
• Ask Siri, or use Control Center or the Action button
• Forgot one? Add it later, with the right date and time

SEE THE PATTERN

• When it last happened, and how often it usually does
• This month compared with the last one
• An optional reminder when something is taking longer than usual

FIND ANYTHING

• A calendar with a color for each category
• A map of where things happened
• Search in names, notes and places

YOUR DATA IS YOURS

• Stored on your iPhone and in your own iCloud
• Export to a spreadsheet, or make a backup and restore it
• No account, no ads and no tracking

In English and Spanish, with Light and Dark Mode.
```

**What's New** (limit 4000)

```
• Widgets for the Home Screen and Lock Screen
• Log an event with Siri, Control Center or the Action button
• Insights: when it last happened, how often it usually does, and this month compared with the last
• Optional reminders when something is taking longer than usual
• Add an event you forgot, with the right date and time
• Search in notes and places too
• Export to a spreadsheet, back up and restore
• Now in Spanish
• The app asks for your location only when you use it, and for notifications only if you turn on a reminder
• Many fixes, and a faster app
```

**Keywords** (limit 100)

```
counter,tracker,habit,log,diary,journal,tally,daily,routine,streak,calendar,map,widget,count,events
```

**Support URL**

```
https://ricardopsantos.org/contact
```

**Marketing URL**: optional

```
https://github.com/ricardopsantos/HitHappens
```

**Screenshots**, in this order

| Slot | Size | Files |
|---|---|---|
| iPhone 6.9" | 1320 × 2868 | [1-favorites](Screens-2.1.0/en-1-favorites.jpg), [2-insights](Screens-2.1.0/en-2-insights.jpg), [3-trackers](Screens-2.1.0/en-3-trackers.jpg), [4-calendar](Screens-2.1.0/en-4-calendar.jpg), [5-map](Screens-2.1.0/en-5-map.jpg) |

### Spanish (Spain)

**Promotional text** (limit 170)

```
Nuevo: registra un evento desde un widget, con Siri o el centro de control, descubre cada cuánto pasan las cosas y recibe un aviso si algo tarda más de lo habitual.
```

**Description** (limit 4000)

```
¿Cuándo fuiste al gimnasio por última vez? ¿Cuántos libros has leído este año? Hit Happens cuenta las cosas que pasan en tu vida, toque a toque.

Crea un contador para lo que quieras: cafés, conciertos, entrenamientos, cortes de pelo, dolores de cabeza. Cuando ocurra, toca el contador. La fecha se guarda sola, y también el lugar, si quieres.

REGÍSTRALO EN UN SEGUNDO

• Toca el contador en la app
• Usa un widget en la pantalla de inicio o de bloqueo
• Pídeselo a Siri, o usa el centro de control o el botón de acción
• ¿Se te olvidó? Añádelo después, con su fecha y hora

DESCUBRE CADA CUÁNTO

• Cuándo fue la última vez y cada cuánto suele pasar
• Este mes comparado con el anterior
• Un aviso opcional cuando algo tarda más de lo habitual

ENCUÉNTRALO TODO

• Un calendario con un color para cada categoría
• Un mapa de los lugares
• Búsqueda en nombres, notas y lugares

TUS DATOS SON TUYOS

• Guardados en tu iPhone y en tu propio iCloud
• Expórtalos a una hoja de cálculo, o haz una copia de seguridad y restáurala
• Sin cuenta, sin anuncios y sin rastreo

En español e inglés, con modo claro y oscuro.
```

**What's New** (limit 4000)

```
• Widgets para la pantalla de inicio y de bloqueo
• Registra un evento con Siri, el centro de control o el botón de acción
• Resumen: cuándo fue la última vez, cada cuánto suele pasar y este mes comparado con el anterior
• Avisos opcionales cuando algo tarda más de lo habitual
• Añade un evento que se te olvidó, con su fecha y hora
• Busca también en notas y lugares
• Exporta a una hoja de cálculo, haz una copia de seguridad y restáurala
• Ahora en español
• La app solo pide tu ubicación cuando la usas, y las notificaciones solo si activas un aviso
• Muchas correcciones, y una app más rápida
```

**Keywords** (limit 100)

```
contador,hábitos,registro,diario,rutina,seguimiento,eventos,calendario,mapa,widget,contar,veces
```

**Support URL** and **Marketing URL**: the same as in English

**Screenshots**, in this order

| Slot | Size | Files |
|---|---|---|
| iPhone 6.9" | 1320 × 2868 | [1-favorites](Screens-2.1.0/es-1-favorites.jpg), [2-insights](Screens-2.1.0/es-2-insights.jpg), [3-trackers](Screens-2.1.0/es-3-trackers.jpg), [4-calendar](Screens-2.1.0/es-4-calendar.jpg), [5-map](Screens-2.1.0/es-5-map.jpg) |

Delete the 1.0 screenshots: they show the old design.

## 5. Rest of the version page

| Field | Enter |
|---|---|
| Version | `2.1.0` |
| Copyright | `2026 Ricardo Santos` |
| Build | The one uploaded from Xcode (2.1.0, build 1). No signed build with the widget exists yet |
| Encryption | App Store Connect asks, because the app does not declare it. Check the answer: the app uses the iPhone's own encryption and has code of its own to hide its settings |
| Sign-in required | Off |
| Contact information | Your name, phone and an email you read. Apple writes there if the review has a problem |
| Release | Manually, so you choose the day |

**Notes** for App Review

```
No account is needed. The app starts with some sample trackers. Tap a counter to log an event; press and hold its name to log one from earlier.

Location is optional: it is requested the first time you tap a tracker that saves the place, or open the map. Notifications are requested only when a reminder is turned on, in the details of a tracker with events on 4 different days or more.

Data stays on the device and in the user's private iCloud.
```
