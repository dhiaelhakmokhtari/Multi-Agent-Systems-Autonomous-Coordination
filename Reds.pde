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
    newHarvester(); 
    
    // YOUR STRATEGY
    brain[5].z = 2; // 2 Explorers
    brain[5].x = 5; // 5 Harvesters
    brain[5].y = 1; // 1 Launcher
  }

  void go() {
    handleMessages();

    // =========================================================
    // 0. FOOD SCANNER (Targeted)
    // =========================================================
    // 1. Look for food
    ArrayList<Burger> seenFood = perceiveBurgers();
    
    // 2. Look ONLY for friendly Harvesters
    ArrayList harvesters = perceiveRobots(friend, HARVESTER);
    
    if ((seenFood != null) && (harvesters != null)) {
        for (Burger b : seenFood) {
            PVector foodPos = new PVector(b.pos.x, b.pos.y);
            
            // Tell every Harvester individually
            for (int k=0; k<harvesters.size(); k++) {
                 Robot r = (Robot)harvesters.get(k);
                 informAboutFood(r, foodPos); 
            }
        }
    }

    // =========================================================
    // 1. AMMO MANAGEMENT
    // =========================================================
    if ((bullets < 10) && (energy > 2000)) newBullets(50);
    if ((fafs < 10) && (energy > 2000)) newFafs(10);


    // =========================================================
    // 2. DEFENSE SYSTEM
    // =========================================================
    Robot bob = (Robot)minDist(perceiveRobots(ennemy));
    
    if (bob != null) {
       heading = towards(bob);
       if (perceiveRobotsInCone(heading, friend) == null) {
          launchFaf(bob);
       }
    }

    // =========================================================
    // 3. PRODUCTION QUEUE
    // =========================================================
    
    // Priority 1: Explorers
    if ((brain[5].z > 0) && (energy >= 2500)) { 
      if (newExplorer()) brain[5].z--;
    } 
    // Priority 2: Launchers
    else if ((brain[5].y > 0) && (energy >= 4000)) { 
      if (newRocketLauncher()) brain[5].y--;
    } 
    // Priority 3: Harvesters
    else if ((brain[5].x > 0) && (energy >= 3000)) { 
      if (newHarvester()) brain[5].x--;
    } 
    // Priority 4: Rich Mode
    else if (energy > 12000) {
      int roll = (int)random(100);
      if (roll < 45) brain[5].x++;      
      else if (roll < 85) brain[5].y++; 
      else brain[5].z++;                
    }
  }

  void handleMessages() {
    Message msg;
    for (int i=0; i<messages.size(); i++) {
      msg = messages.get(i);
      
      if (msg.type == ASK_FOR_ENERGY) {
        if (energy > 1000 + msg.args[0]) giveEnergy(msg.alice, msg.args[0]);
      } 
      else if (msg.type == ASK_FOR_BULLETS) {
        if (energy > 1000 + msg.args[0] * 10) giveBullets(msg.alice, msg.args[0]);
      } 
      else if (msg.type == INFORM_ABOUT_TARGET) {
        if (msg.args[2] == BASE) { 
           PVector targetPos = new PVector(msg.args[0], msg.args[1]);
           ArrayList friends = perceiveRobots(friend);
           if (friends != null) {
             for (int k=0; k<friends.size(); k++) {
                Robot r = (Robot)friends.get(k);
                informAboutXYTarget(r, targetPos);
             }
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
  
  RedHarvester(PVector pos, color c, ArrayList b, Team t) {
    super(pos, c, b, t);
  }

  void setup() {}

  void go() {
    handleMessages();

    // 1. EAT NEARBY FOOD
    Burger b = (Burger)minDist(perceiveBurgers());
    if ((b != null) && (distance(b) <= 2)) {
      takeFood(b);
    }

    // 2. CHECK STATUS
    if ((carryingFood >= 800) || (energy < 100)) {
      brain[4].x = 1; // Go Home
    }

    // 3. EXECUTE STATE
    if (brain[4].x == 1) {
      goBackToBase();
    } else {
      goAndEat();
    }
  }

  // --- RETURN TO BASE + FARMING (The Green Strategy) ---
  void goBackToBase() {
    Base bob = (Base)minDist(myBases);
    if (bob != null) {
      float dist = distance(bob);
      
      // A. Wall Defense (Your Strategy)
      if ((dist > basePerception) && (dist < basePerception + 1)) dropWall();

      // B. FARMING (The Green Team Strategy) - ADDED HERE
      // While walking home, if we have spare energy & food, plant a seed.
      if ((energy > 100) && (carryingFood > 100)) {
         if (dist < basePerception) {
             plantSeed(); 
         }
      }

      // C. Delivery Logic
      if (dist <= 2) {
        giveFood(bob, carryingFood);
        if (energy < 500) askForEnergy(bob, 1500 - energy);
        brain[4].x = 0; 
        right(180); 
      } else {
        heading = towards(bob) + random(-radians(20), radians(20));
        tryToMoveForward();
      }
    }
  }

  // --- EXPLORE ---
  void goAndEat() {
    Wall wally = (Wall)minDist(perceiveWalls());
    Base bob = (Base)minDist(myBases); 
    
    // 1. Clean Walls
    if (bob != null) {
      float dist = distance(bob);
      if ((wally != null) && ((dist < basePerception - 1) || (dist > basePerception + 2))) {
        takeWall(wally);
      }
    }

    // 2. Hunt Food
    Burger zorg = (Burger)minDist(perceiveBurgers());
    if (zorg != null) {
      if (distance(zorg) <= 2) {
        takeFood(zorg);
      } else {
        heading = towards(zorg);
        tryToMoveForward();
      }
    } 
    // 3. Follow Targets
    else if (brain[4].y == 1) {
      if (distance(brain[0]) > 2) {
        heading = towards(brain[0]);
        tryToMoveForward();
      } else {
        brain[4].y = 0; 
      }
    } 
    // 4. JUST WANDER (Removed the Spinning Farm Logic)
    else {
      heading += random(-radians(45), radians(45));
      tryToMoveForward();
    }
  }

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
  
  // ADDED: A variable to remember if we are running away
  boolean retreating = false; 

  RedRocketLauncher(PVector pos, color c, ArrayList b, Team t) {
    super(pos, c, b, t);
  }

  void setup() {}

  void go() {
    handleMessages();

    // =========================================================
    // 0. SURVIVAL MODE
    // =========================================================
    if (energy < 500) retreating = true;
    if (energy > 2000) retreating = false;

    if (retreating) {
        goBackAndHeal();
        return; 
    }
    // =========================================================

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
       
       // --- AIMING MODE ---
       if (distance(visualTarget) < 10) {
          // DIRECT SHOT (WITH SAFETY CHECK)
          float angle = towards(visualTarget.pos);
          if (perceiveRobotsInCone(angle, friend) == null) {
             launchBullet(angle); 
          }
       } else {
          // SNIPER SHOT (Safety Check is inside the method)
          launchPredictive(visualTarget); 
       }
    } 
    else if (target() && brain[0].z == BASE && distance(brain[0]) < 15) {
       // BLIND BASE FIRE (WITH SAFETY CHECK)
       float angle = towards(brain[0]);
       if (perceiveRobotsInCone(angle, friend) == null) {
          launchBullet(angle); 
       }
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
             if (dist > 8) {
                heading = towards(brain[0]);
             } 
             else if (dist < 6) {
                heading = towards(brain[0]); 
             }
             else {
                heading = towards(brain[0]) + HALF_PI;
             }
         } 
         else {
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
    
    // SAFETY CHECK ADDED HERE
    if (perceiveRobotsInCone(angle, friend) == null) {
        launchBullet(angle);
    }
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
  
  // =========================
  // HEALING FUNCTION
  // =========================
  void goBackAndHeal() {
      // Find nearest base
      Base myBase = (Base)minDist(myBases);
      
      if (myBase != null) {
          heading = towards(myBase);
          tryToMoveForward();
          
          // If we are close, ask for a refill
          if (distance(myBase) < 5) {
              askForEnergy(myBase, 1500 - energy);
          }
      }
  }
}
