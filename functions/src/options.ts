import { setGlobalOptions } from "firebase-functions/v2";

// A ceiling on how far any function can scale, so a bug or an attack can't run
// up a bill. Each instance serves 80 requests at once, so this is still 800.
// Imported before everything else: functions read it as they are defined.
setGlobalOptions({ maxInstances: 10 });
