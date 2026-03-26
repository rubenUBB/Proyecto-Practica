#include <WiFi.h>
#include <WiFiUdp.h>

// ========== CONFIGURACIÓN ==========
const char* ssid     = "HONOR X7c";
const char* password = "112233445";
const int localUdpPort = 4242;
// ====================================

// ========== MODO DE PRUEBA ==========
// Cuando está en true, el ESP32 simula las respuestas del Arduino
// internamente (ACK + DONE después de unos segundos).
// Pon en false cuando conectes el Arduino Uno real.
#define MODO_PRUEBA false
const unsigned long SIMULATED_TASK_DURATION = 5000; // 5 segundos de simulación
// =====================================

// Serial2 se usa para comunicarse con el Arduino Uno
// Pines por defecto en ESP32: RX2 = GPIO 16, TX2 = GPIO 17
#define ARDUINO_SERIAL Serial2
#define ARDUINO_BAUD   9600

WiFiUDP udp;

// IP y Puerto del Gestor (para responder por UDP)
IPAddress managerIP;
uint16_t  managerPort = 0;

// Buffer para leer líneas completas del Arduino
String serialBuffer = "";

// --- Variables para el modo de prueba ---
bool simulatingTask = false;
String simulatedTaskID = "";
unsigned long simulatedTaskStart = 0;

void setup() {
  // Serial para debug (Monitor Serie del ESP32)
  Serial.begin(115200);
  delay(1000);

  if (MODO_PRUEBA) {
    Serial.println("\n========== ESP32 — MODO PRUEBA (sin Arduino) ==========\n");
  } else {
    Serial.println("\n========== ESP32 — PUENTE UDP <-> SERIAL ==========\n");
  }

  // Serial2 para comunicación con el Arduino Uno
  ARDUINO_SERIAL.begin(ARDUINO_BAUD);
  Serial.printf("[ESP32] Serial2 iniciado a %d baudios (RX=GPIO16, TX=GPIO17)\n", ARDUINO_BAUD);

  // Conectar Wi-Fi
  Serial.print("[ESP32] Conectando a Wi-Fi: ");
  Serial.println(ssid);
  WiFi.begin(ssid, password);

  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }

  Serial.println("\n[ESP32] ¡Wi-Fi conectado!");
  Serial.print("[ESP32] IP del ESP32: ");
  Serial.println(WiFi.localIP());

  // Iniciar servidor UDP
  udp.begin(localUdpPort);
  Serial.printf("[ESP32] Escuchando UDP en puerto %d\n", localUdpPort);

  if (MODO_PRUEBA) {
    Serial.println("[ESP32] MODO PRUEBA activo: las respuestas ACK y DONE se simulan internamente.");
    Serial.println("[ESP32] Envía un comando UDP (ej: A01:B03:042) para probarlo.\n");
  }
}

// Detecta si un mensaje es un código de prueba de movimiento (número puro)
bool isTestCode(String msg) {
  if (msg.length() == 0) return false;
  for (unsigned int i = 0; i < msg.length(); i++) {
    if (!isDigit(msg.charAt(i))) return false;
  }
  return true;
}

void loop() {
  // =============================================
  //  A) LEER PAQUETES UDP DEL GESTOR
  // =============================================
  int packetSize = udp.parsePacket();
  if (packetSize) {
    // Guardar remitente para responder después
    managerIP   = udp.remoteIP();
    managerPort = udp.remotePort();

    // Leer el contenido del paquete
    char incomingPacket[255];
    int len = udp.read(incomingPacket, 254);
    if (len > 0) incomingPacket[len] = 0;

    String message = String(incomingPacket);
    message.trim();

    // Clasificar el tipo de mensaje para el log
    if (isTestCode(message)) {
      Serial.println("[UDP RECIBIDO][COD. PRUEBA] " + message);
    } else {
      Serial.println("[UDP RECIBIDO] " + message);
    }

    if (MODO_PRUEBA) {
      // ===== MODO PRUEBA: el ESP32 simula al Arduino =====
      handleTestMode(message);
    } else {
      // ===== MODO NORMAL: reenviar al Arduino por Serial =====
      ARDUINO_SERIAL.println(message);
      if (isTestCode(message)) {
        Serial.println("[SERIAL > ARDUINO][COD. PRUEBA] " + message);
      } else {
        Serial.println("[SERIAL > ARDUINO] " + message);
      }
    }
  }

  // =============================================
  //  B) LEER RESPUESTAS DEL ARDUINO POR SERIAL
  //     y reenviarlas al Gestor por UDP
  // =============================================
  
  while (ARDUINO_SERIAL.available()) {
    char c = ARDUINO_SERIAL.read();

    if (c == '\n') {
      serialBuffer.trim();

      if (serialBuffer.length() > 0) {
        Serial.println("[SERIAL < ARDUINO] " + serialBuffer);

        if (serialBuffer.startsWith("ACK:") ||
            serialBuffer.startsWith("DONE:") ||
            serialBuffer.startsWith("ERR:")) {
          sendUDPResponse(serialBuffer);
        } else {
          Serial.println("[ESP32] Mensaje del Arduino ignorado: " + serialBuffer);
        }
      }

      serialBuffer = "";
    } else if (c != '\r') {
      serialBuffer += c;
    }
  }
  

  // =============================================
  //  C) MODO PRUEBA: simular que la tarea termina
  // =============================================
  if (MODO_PRUEBA && simulatingTask) {
    unsigned long elapsed = millis() - simulatedTaskStart;

    // Mostrar progreso cada segundo
    static unsigned long lastPrint = 0;
    if (millis() - lastPrint >= 1000) {
      lastPrint = millis();
      Serial.printf("[SIMULACION] Tarea %s en progreso... (%lu/%lu ms)\n",
        simulatedTaskID.c_str(), elapsed, SIMULATED_TASK_DURATION);
    }

    // Tarea completada
    if (elapsed >= SIMULATED_TASK_DURATION) {
      simulatingTask = false;
      Serial.printf("[SIMULACION] Tarea %s completada!\n", simulatedTaskID.c_str());
      sendUDPResponse("DONE:" + simulatedTaskID);
      simulatedTaskID = "";
    }
  }
}

// =============================================
//  MODO PRUEBA: procesar el mensaje internamente
// =============================================
void handleTestMode(String message) {
  if (message == "STOP") {
    Serial.println("[SIMULACION] PARADA DE EMERGENCIA recibida.");
    simulatingTask = false;
    simulatedTaskID = "";
    return;
  }

  // Ignorar mensajes que no sean comandos de tarea
  if (message.startsWith("ACK:") || message.startsWith("DONE:") || message.startsWith("ERR:")) {
    return;
  }

  // --- CÓDIGO DE PRUEBA DE MOVIMIENTO (número puro) ---
  if (isTestCode(message)) {
    Serial.printf("[SIMULACION] Codigo de prueba recibido: %s\n", message.c_str());
    // En modo prueba, solo confirmamos que se recibió
    // El Arduino real ejecutaría el movimiento correspondiente
    sendUDPResponse("TEST_OK:" + message);
    return;
  }

  // --- COMANDO DE TRASLADO (formato SRC:DST:ID) ---
  int firstColon  = message.indexOf(':');
  int secondColon = message.indexOf(':', firstColon + 1);

  if (firstColon != -1 && secondColon != -1) {
    String src = message.substring(0, firstColon);
    String dst = message.substring(firstColon + 1, secondColon);
    String id  = message.substring(secondColon + 1);

    Serial.printf("[SIMULACION] Tarea recibida: %s -> %s (ID: %s)\n", src.c_str(), dst.c_str(), id.c_str());

    // 1) Enviar ACK inmediato
    sendUDPResponse("ACK:" + id);

    // 2) Iniciar simulación de ejecución
    simulatingTask = true;
    simulatedTaskID = id;
    simulatedTaskStart = millis();

    Serial.printf("[SIMULACION] Ejecutando tarea... DONE se enviara en %lu ms\n", SIMULATED_TASK_DURATION);
  } else {
    Serial.println("[SIMULACION] Formato no reconocido: " + message);
  }
}

// =============================================
//  Enviar respuesta UDP al Gestor
// =============================================
void sendUDPResponse(String text) {
  if (managerPort != 0) {
    udp.beginPacket(managerIP, managerPort);
    udp.print(text);
    udp.endPacket();
    Serial.println("[UDP ENVIADO] " + text);
  } else {
    Serial.println("[ESP32][ERROR] No hay gestor registrado para responder.");
  }
}
