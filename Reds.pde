  ///////////////////////////////////////////////////////////////////////////
//
// The code for the red team
// ===========================
//
///////////////////////////////////////////////////////////////////////////

class RedTeam extends Team {
  final int MY_CUSTOM_MSG = 5;
  
  PVector base1, base2;

  // coordinates of the 2 bases, chosen in the rectangle with corners
  // (width/2, 0) and (width, height-100)
  RedTeam() {
    // first base
    base1 = new PVector(width/2 + 300, (height - 100)/2 - 150);
    // second base
    base2 = new PVector(width/2 + 300, (height - 100)/2 + 150);
  }  
}

interface RedRobot {
}

///////////////////////////////////////////////////////////////////////////
//
// The code for the green bases
//
///////////////////////////////////////////////////////////////////////////


class RedBase extends Base implements RedRobot {
  RedBase(PVector p, color c, Team t) {
    super(p, c, t);
  }

  void setup() {
    newHarvester(); // 1. Free Unit
    
    // STRATEGY: 2 SCOUTS + ECONOMY
    brain[5].z = 2; // 2. Build TWO Explorers (The "Binoculars")
    brain[5].x = 5; // 3. Then build 5 Harvesters (The Economy)
    brain[5].y = 1; // 4. Then 1 Launcher (The Bodyguard)
  }

  void go() {
    handleMessages();

    // --- PANIC MODE (Emergency Defense) ---
    //ArrayList<Robot> visibleEnemies = perceiveRobots(ennemy);
    //if (visibleEnemies != null && visibleEnemies.size() > 0) {
       // If we see an enemy, build a Launcher IMMEDIATELY (ignore economy)
      // if (energy >= launcherCost) { 
        //  if (newRocketLauncher()) {
          //   if (brain[5].x > 0) brain[5].x--; 
            // return; 
          //}
       //}
    //}

    // --- NEW PRIORITY QUEUE (Explorers First!) ---
    
    // Priority 1: Explorers (We need 2 of these ASAP)
    if ((brain[5].z > 0) && (energy >= 1000 + explorerCost)) {
      if (newExplorer()) brain[5].z--;
    } 
    // Priority 2: Launchers (If queued)
    else if ((brain[5].y > 0) && (energy >= 1000 + launcherCost)) {
      if (newRocketLauncher()) brain[5].y--;
    } 
    // Priority 3: Harvesters (Economy)
    else if ((brain[5].x > 0) && (energy >= 1000 + harvesterCost)) {
      if (newHarvester()) brain[5].x--;
    } 
    // Priority 4: Rich Mode (Late Game Army)
    else if (energy > 12000) {
      int roll = (int)random(100);
      if (roll < 60) brain[5].y++;      // 60% Launchers
      else if (roll < 75) brain[5].z++; // 15% Explorers
      else brain[5].x++;                // 25% Harvesters
    }

    // Turrets
    if ((bullets < 20) && (energy > 1000)) newBullets(50); 
    
    Robot bob = (Robot)minDist(perceiveRobots(ennemy));
    if (bob != null) {
      heading = towards(bob);
      if (perceiveRobotsInCone(friend, heading) == null) launchFaf(bob);
    }
  }

  void handleMessages() {
    Message msg;
    for (int i=0; i<messages.size(); i++) {
      msg = messages.get(i);
      if (msg.type == ASK_FOR_ENERGY) {
        if (energy > 1000 + msg.args[0]) giveEnergy(msg.alice, msg.args[0]);
      } else if (msg.type == ASK_FOR_BULLETS) {
        if (energy > 1000 + msg.args[0] * bulletCost) giveBullets(msg.alice, msg.args[0]);
      } else if (msg.type == INFORM_ABOUT_TARGET) {
        if (msg.args[2] == BASE) { 
           PVector targetPos = new PVector(msg.args[0], msg.args[1]);
           ArrayList<Robot> friends = perceiveRobots(friend);
           if (friends != null) {
             for (Robot r : friends) informAboutXYTarget(r, targetPos);
           }
        }
      }
    }
    flushMessages();
  }
}


///////////////////////////////////////////////////////////////////////////
//
// The code for the green explorers
//
///////////////////////////////////////////////////////////////////////////
// map of the brain:
//   4.x = (0 = exploration | 1 = go back to base)
//   4.y = (0 = no target | 1 = locked target)
//   0.x / 0.y = coordinates of the target
//   0.z = type of the target
///////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////
//
// The code for the red explorers
//
///////////////////////////////////////////////////////////////////////////


class RedExplorer extends Explorer implements RedRobot {
  RedExplorer(PVector pos, color c, ArrayList b, Team t) {
    super(pos, c, b, t);
  }
  
  float explorationAngle = random(TWO_PI);
  int stepsInDirection = 0;


  void setup() {}

  void go() {
    // 1. SHARED VISION (The Primary Job)
    // Always scan for enemies and tell the Launchers immediately.
    lookForEnnemyBase();
    driveRocketLaunchers();
    driveHarvesters(); // Tell Harvesters about food we see

    // 2. SELF PRESERVATION
    // If running out of energy, go home to refuel.
    if (energy < 100) brain[4].x = 1;

    if (brain[4].x == 1) {
      goBackToBase();
    } 
    else {
      // 3. SATELLITE MODE (Pure Exploration)
      // Spiral / Orbit logic to cover maximum ground
      Base myBase = (Base)minDist(myBases);
      if (myBase != null && distance(myBase) < 10) {
         // If too close to home, fly out to expand vision
         heading = towards(myBase) + PI; 
      } else {
         // Random wide search
         heading += random(-radians(20), radians(20)); 
      }
      tryToMoveForward();
    }
    
    // Clear queue (We don't listen to Harvester calls anymore)
    flushMessages();
  }

  // --- HELPERS ---

  void goBackToBase() {
    Base bob = (Base)minDist(myBases);
    if (bob != null) {
      float dist = distance(bob);
      if (dist <= 2) {
        if (energy < 500) askForEnergy(bob, 1500 - energy);
        brain[4].x = 0; // Go back to scouting
        right(180);
      } else {
        heading = towards(bob) + random(-radians(20), radians(20));
        tryToMoveForward();
      }
    }
  }

  void driveRocketLaunchers() {
    Robot bob = (Robot)oneOf(perceiveRobots(ennemy));
    if (bob != null) {
      RocketLauncher rocky = (RocketLauncher)oneOf(perceiveRobots(friend, LAUNCHER));
      if (rocky != null) informAboutTarget(rocky, bob);
    }
  }
  
  void driveHarvesters() {
    Burger burger = (Burger)oneOf(perceiveBurgers());
    if (burger != null) {
      Harvester harvey = (Harvester)oneOf(perceiveRobots(friend, HARVESTER));
      if (harvey != null) informAboutFood(harvey, burger.pos);
    }
  }

  void lookForEnnemyBase() {
    Base babe = (Base)oneOf(perceiveRobots(ennemy, BASE));
    if (babe != null) {
      Explorer explo = (Explorer)oneOf(perceiveRobots(friend, EXPLORER));
      if (explo != null) informAboutTarget(explo, babe);
      Base basy = (Base)oneOf(perceiveRobots(friend, BASE));
      if (basy != null) informAboutTarget(basy, babe);
    }
  }

  void tryToMoveForward() {
    if (!freeAhead(speed)) right(random(360));
    if (freeAhead(speed)) forward(speed);
  }
}


///////////////////////////////////////////////////////////////////////////
//
// The code for the green harvesters
//
///////////////////////////////////////////////////////////////////////////
// map of the brain:
//   4.x = (0 = look for food | 1 = go back to base) 
//   4.y = (0 = no food found | 1 = food found)
//   0.x / 0.y = position of the localized food
///////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////
//
// The code for the red harvesters
//
///////////////////////////////////////////////////////////////////////////


class RedHarvester extends Harvester implements RedRobot {
  // Constructor
  RedHarvester(PVector pos, color c, ArrayList b, Team t) {
    super(pos, c, b, t);
  }

  void setup() {}

  void go() {
    // 1. Handle incoming messages first
    handleMessages();

    // 2. CHECK: If food is right next to us, eat it immediately
    Burger b = (Burger)minDist(perceiveBurgers());
    if ((b != null) && (distance(b) <= 2)) {
      takeFood(b);
    }

    // 3. DECIDE: Do we need to go home?
    // Use 1300 threshold as you requested (Green uses 200)
    if ((carryingFood >= 800) || (energy < 100)) {
      brain[4].x = 1; // Set state to "Go Home"
    }

    // 4. EXECUTE STATE
    if (brain[4].x == 1) {
      goBackToBase();
    } else {
      goAndEat();
    }
  }

  // --- LOGIC FROM GREEN TEAM: RETURN TO BASE ---
  void goBackToBase() {
    Base bob = (Base)minDist(myBases);
    if (bob != null) {
      float dist = distance(bob);
      
      // OPTIONAL: Drop walls near base like Green team does (Defense)
      if ((dist > basePerception) && (dist < basePerception + 1)) {
        dropWall();
      }

      // THE CRITICAL FIX:
      if (dist <= 2) {
        // A. Deliver
        giveFood(bob, carryingFood);
        
        // B. Refuel
        if (energy < 500) askForEnergy(bob, 1500 - energy);
        
        // C. RESET STATE IMMEDIATELY
        brain[4].x = 0; // Switch to Explore Mode
        
        // D. PHYSICAL UNSTICKING
        right(180); // Turn completely around
      } else {
        // Still walking home...
        heading = towards(bob) + random(-radians(20), radians(20));
        tryToMoveForward();
      }
    }
  }

  // --- LOGIC FROM GREEN TEAM: EXPLORE ---
  void goAndEat() {
    // 1. Clean up walls (optional Green strategy)
    Wall wally = (Wall)minDist(perceiveWalls());
    Base bob = (Base)minDist(myBases);
    if (bob != null) {
      float dist = distance(bob);
      // Only eat walls that aren't part of the base's shield ring
      if ((wally != null) && ((dist < basePerception - 1) || (dist > basePerception + 2))) {
        takeWall(wally);
      }
    }

    // 2. Hunt for Food
    Burger zorg = (Burger)minDist(perceiveBurgers());
    if (zorg != null) {
      if (distance(zorg) <= 2) {
        takeFood(zorg);
      } else {
        heading = towards(zorg) + random(-radians(20), radians(20));
        tryToMoveForward();
      }
    } 
    // 3. Follow Message Targets (from Explorers)
    else if (brain[4].y == 1) {
      if (distance(brain[0]) > 2) {
        heading = towards(brain[0]);
        tryToMoveForward();
      } else {
        brain[4].y = 0; // Arrived
      }
    } 
    // 4. Random Search
    else {
      heading += random(-radians(45), radians(45));
      tryToMoveForward();
    }
  }

  // Standard movement with obstacle avoidance
  void tryToMoveForward() {
    if (!freeAhead(speed)) right(random(360));
    if (freeAhead(speed)) forward(speed);
  }

  void handleMessages() {
    float d = width;
    PVector p = new PVector();
    Message msg;
    for (int i=0; i<messages.size(); i++) {
      msg = messages.get(i);
      if (msg.type == INFORM_ABOUT_FOOD) {
        p.x = msg.args[0];
        p.y = msg.args[1];
        if (distance(p) < d) {
          brain[0].x = p.x;
          brain[0].y = p.y;
          d = distance(p);
          brain[4].y = 1;
        }
      }
    }
    flushMessages();
  }
}

///////////////////////////////////////////////////////////////////////////
//
// The code for the green rocket launchers
//
///////////////////////////////////////////////////////////////////////////
// map of the brain:
//   0.x / 0.y = position of the target
//   0.z = breed of the target
//   4.x = (0 = look for target | 1 = go back to base) 
//   4.y = (0 = no target | 1 = localized target)
///////////////////////////////////////////////////////////////////////////
class RedRocketLauncher extends RocketLauncher implements RedRobot {

  RedRocketLauncher(PVector pos, color c, ArrayList b, Team t) {
    super(pos, c, b, t);
  }

  void setup() {}

  void go() {
    handleMessages();
    selectTarget(); 
    
    // =========================================================
    // 1. FIRE CONTROL (GUNS)
    // =========================================================
    Robot visualTarget = null;
    ArrayList<Robot> visibleEnemies = perceiveRobots(ennemy);
    
    // A. Priority Sorting
    if (visibleEnemies != null) {
       for (Robot r : visibleEnemies) {
          if (r.breed == BASE) { visualTarget = r; break; }
       }
       if (visualTarget == null) {
          visualTarget = (Robot)minDist(visibleEnemies);
       }
    }

    // B. Shooting Logic
    if (visualTarget != null) {
       // UPDATE TRACKING
       int currentPriority = (brain[4].y == 1) ? getPriority((int)brain[0].z) : 0;
       int newPriority = getPriority(visualTarget.breed);
       
       if (newPriority >= currentPriority) {
           brain[0].x = visualTarget.pos.x;
           brain[0].y = visualTarget.pos.y;
           brain[0].z = visualTarget.breed;
           brain[4].y = 1; 
           brain[4].x = 0; 
       }
       
       // --- THE FIX: AIMING MODE ---
       // If target is close (< 10), use DIRECT FIRE. Prediction fails at close range.
       // If target is far (> 10), use PREDICTIVE FIRE.
       if (distance(visualTarget) < 10) {
          launchBullet(towards(visualTarget.pos)); // Direct Shot
       } else {
          launchPredictive(visualTarget); // Sniper Shot
       }
    } 
    else if (target() && brain[0].z == BASE && distance(brain[0]) < 15) {
       launchBullet(towards(brain[0])); // Blind Base Fire
    }


    // =========================================================
    // 2. MOVEMENT (LEGS)
    // =========================================================
    if (target()) {
      float dist = distance(brain[0]);
      int type = (int)brain[0].z;

      // --- MOVEMENT STABILIZATION ---
      if (dist < 3) {
         heading = towards(brain[0]) + PI; // Too close, back up
      } 
      else if (type == BASE) {
         // SIEGE: Orbit
         if (dist > 5) heading = towards(brain[0]);
         else heading = towards(brain[0]) + HALF_PI;
      } 
      else {
         // COMBAT:
         if (visualTarget != null) {
             // We see the enemy.
             if (dist > 8) {
                // Far away? Approach.
                heading = towards(brain[0]);
             } 
             else if (dist < 6) {
                // --- THE SPIN FIX ---
                // If we are VERY close (< 6), STOP ORBITING.
                // Just face him. This stops the "dizzy spin" and lets us aim.
                heading = towards(brain[0]); 
             }
             else {
                // Sweet spot (6-8)? Orbit.
                heading = towards(brain[0]) + HALF_PI;
             }
         } 
         else {
             // PURSUIT: Don't see him? Run straight at last known spot.
             heading = towards(brain[0]);
         }
      }
      tryToMoveForward();

      // =========================================================
      // 3. TARGET LOST TIMER
      // =========================================================
      if (visualTarget == null) {
         brain[4].x++; 
         if (brain[4].x > 60) clearTarget(); 
      }
    } 
    else {
      // PATROL
      heading += random(-radians(45), radians(45));
      tryToMoveForward();
    }
  }

  // =========================
  // TARGET SELECTION
  // =========================
  void selectTarget() {
    if (brain[4].y == 1) return; 

    ArrayList<Robot> visibleEnemies = perceiveRobots(ennemy);
    if (visibleEnemies != null) {
      Robot best = null;
      int maxP = -1;
      
      for (Robot r : visibleEnemies) {
         int p = getPriority(r.breed);
         if (p > maxP) {
            maxP = p;
            best = r;
         } else if (p == maxP) {
            if (best == null || distance(r) < distance(best)) best = r;
         }
      }
      
      if (best != null) {
         brain[0].x = best.pos.x;
         brain[0].y = best.pos.y;
         brain[0].z = best.breed;
         brain[4].y = 1;
         brain[4].x = 0;
      }
    }
  }

  // =========================
  // RADIO HANDLING
  // =========================
  void handleMessages() {
    Message msg;
    for (int i=0; i<messages.size(); i++) {
      msg = messages.get(i);
      if (msg.type == INFORM_ABOUT_TARGET) {
        float msgX = msg.args[0];
        float msgY = msg.args[1];
        int msgType = (int)msg.args[2];
        
        if (dist(pos.x, pos.y, msgX, msgY) < 15 && perceiveRobots(ennemy) == null) continue;

        int myPriority = (brain[4].y == 1) ? getPriority((int)brain[0].z) : 0;
        int msgPriority = getPriority(msgType);

        if (msgPriority > myPriority || myPriority == 0) {
           brain[0].x = msgX;
           brain[0].y = msgY;
           brain[0].z = msgType;
           brain[4].y = 1; 
           brain[4].x = 0; 
        }
      }
    }
    flushMessages();
  }

  int getPriority(int type) {
     if (type == BASE) return 3;
     if (type == LAUNCHER) return 2;
     if (type == HARVESTER) return 1;
     return 0;
  }
  
  void clearTarget() {
     brain[4].y = 0;
     brain[4].x = 0;
     brain[0].z = 0;
  }

  void launchPredictive(Robot target) {
    float bulletSpeed = 4.0;
    float dist = distance(target);
    float travelTime = dist / bulletSpeed;
    float futureX = target.pos.x + cos(target.heading) * target.speed * patchSize * travelTime;
    float futureY = target.pos.y + sin(target.heading) * target.speed * patchSize * travelTime;
    PVector futurePos = new PVector(futureX, futureY);
    float angle = towards(futurePos);
    launchBullet(angle);
  }

  void tryToMoveForward() {
    if (freeAhead(speed)) {
        forward(speed);
    } else {
        right(radians(45));
    }
  }

  boolean target() {
    return (brain[4].y == 1);
  }
}
