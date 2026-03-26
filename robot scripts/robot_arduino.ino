#define trigPin 12
#define echoPin 13
#define pinIN1 10 // Left
#define pinIN2 11 // Left
#define pinIN3 7 // Right
#define pinIN4 8 // Right
#define pinSensorL 2
#define pinSensorR 3

volatile long left_count = 0; 
volatile long right_count = 0; 
const long cont_rev = 30;  // Creo que es 90 con nuevos sensores, no seguro todavia
const float cm_per_rev = 20.74; 

int cm_input = 0;
int dir_input = 0;
int input = 0;



String currentTaskID  = "";
String currentSrc     = "";
String currentDst     = "";
bool   isWorking      = false;
unsigned long taskStartTime = 0;
const unsigned long taskDuration = 5000;

void setup() {
  Serial.begin(9600);

  
  pinMode(trigPin, OUTPUT);
  pinMode(echoPin, INPUT);

  pinMode(pinIN1, OUTPUT);
  pinMode(pinIN2, OUTPUT);
  pinMode(pinIN3, OUTPUT);
  pinMode(pinIN4, OUTPUT);

  pinMode(pinSensorL, INPUT_PULLUP); 
  pinMode(pinSensorR, INPUT_PULLUP); 

  attachInterrupt(digitalPinToInterrupt(pinSensorL), left_counter, RISING);
  attachInterrupt(digitalPinToInterrupt(pinSensorR), right_counter, RISING);
}

void loop() {
  if (Serial.available()) {
    String message = Serial.readStringUntil('\n');
    message.trim();

    if (message.length() == 0) return;

    if (message == "STOP") {
      isWorking = false;
      currentTaskID = "";
      stop();
      return;
    }

    int firstColon  = message.indexOf(':');
    int secondColon = message.indexOf(':', firstColon + 1);

    if (firstColon != -1 && secondColon != -1) {
      currentSrc    = message.substring(0, firstColon);
      currentDst    = message.substring(firstColon + 1, secondColon);
      currentTaskID = message.substring(secondColon + 1);

      Serial.println("ACK:" + currentTaskID);

      isWorking = true;
      taskStartTime = millis();
      //startMotors();
    }

    else {
      input = message.toInt();

      isWorking = true;
    }
  }

  if (isWorking) {
    /*if (millis() - taskStartTime >= taskDuration) {
      // Tarea completada con éxito
      isWorking = false;
      stopMotors();

      // Enviar DONE al ESP32 (que lo reenviará al Gestor por UDP)
      Serial.println("DONE:" + currentTaskID);
      currentTaskID = "";
    }*/

    // Si necesitas reportar un error durante la ejecución:
    // isWorking = false;
    // stopMotors();
    // Serial.println("ERR:" + currentTaskID + ":sin_stock");

    switch (input) {
      case 0:
        stop();
        break;
      case 1:
        forward();
        break;
      case 2:
        backward();
        break;
      case 3:
        turn_right();
        break;
      case 4:
        turn_left();
        break;
    }
  }
}


void left_counter() {
  left_count++;
}
void right_counter() {
  right_count++;
}

// direction: 1 Adelante, 2 Atras, 0 Stop
void move_distance(int cm_input, int direction) {
  long rev = (cm_input * cont_rev) / cm_per_rev;
  int count_l = left_count;
  int count_r = right_count;

  while (((left_count - count_l) <= rev) && ((right_count - count_r) <= rev)) {
    left_wheel(direction);
    right_wheel(direction);
    delay(100);
  }
  left_wheel(0);
  right_wheel(0);
}
void left_distance(int cm_input, int direction) {
  int rev = (cm_input * cont_rev) / cm_per_rev;
  int current_count = left_count;

  while ((left_count - current_count) <= rev) {
    left_wheel(direction);
  }
  left_wheel(0);
}
void right_distance(int cm_input, int direction) {
  int rev = (cm_input * cont_rev) / cm_per_rev;
  int current_count = right_count;

  while ((right_count - current_count) <= rev) {
    right_wheel(direction);
  }
  right_wheel(0);
}

// direction: 1 Adelante, 2 Atras, 0 Stop
void left_wheel(int direction) {
  if (direction == 1) { // Adeltante
    digitalWrite(pinIN1, HIGH);
    digitalWrite(pinIN2, LOW);
  }
  else if (direction == 2) { // Atras
    digitalWrite(pinIN1, LOW);
    digitalWrite(pinIN2, HIGH);
  }
  else { // Stop
    digitalWrite(pinIN1, LOW);
    digitalWrite(pinIN2, LOW);
  }
}
void right_wheel(int direction) {
  if (direction == 1) { // Adeltante
    digitalWrite(pinIN4, HIGH);
    digitalWrite(pinIN3, LOW);
  }
  else if (direction == 2) { // Atras
    digitalWrite(pinIN4, LOW);
    digitalWrite(pinIN3, HIGH);
  }
  else { // Stop
    digitalWrite(pinIN4, LOW);
    digitalWrite(pinIN3, LOW);
  }
}

void forward() {
  left_wheel(1);
  right_wheel(1);
}
void backward() {
  left_wheel(2);
  right_wheel(2);
}
void turn_left() {
  left_wheel(2);
  right_wheel(1);
}
void turn_right() {
  left_wheel(1);
  right_wheel(2);
}
void stop() {
  left_wheel(0);
  right_wheel(0);
}

int get_distance() {
  digitalWrite(trigPin, LOW);
  delayMicroseconds(2);
  digitalWrite(trigPin, HIGH);
  delayMicroseconds(10);
  digitalWrite(trigPin, LOW);

  return (pulseIn(echoPin, HIGH) * 0.0343) / 2;
}
