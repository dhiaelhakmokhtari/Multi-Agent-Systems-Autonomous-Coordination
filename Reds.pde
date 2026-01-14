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
  //
  // constructor
  // ===========
  //
  RedBase(PVector p, color c, Team t) {
    super(p, c, t);
  }

  //
  // setup
  // =====
  // > called at the creation of the base
  //
  void setup() {
    // creates a new harvester
    newHarvester();
    // 7 more harvesters to create
    brain[5].x = 7;
  }

  //
  // go
  // ==
  // > called at each iteration of the game
  // > defines the behavior of the agent
  //
  void go() {
    // handle received messages 
    handleMessages();

    // creates new robots depending on energy and the state of brain[5]
    if ((brain[5].x > 0) && (energy >= 1000 + harvesterCost)) {
      // 1st priority = creates harvesters 
      if (newHarvester())
        brain[5].x--;
    } else if ((brain[5].y > 0) && (energy >= 1000 + launcherCost)) {
      // 2nd priority = creates rocket launchers 
      if (newRocketLauncher())
        brain[5].y--;
    } else if ((brain[5].z > 0) && (energy >= 1000 + explorerCost)) {
      // 3rd priority = creates explorers 
      if (newExplorer())
        brain[5].z--;
    } else if (energy > 12000) {
      // if no robot in the pipe and enough energy 
      if ((int)random(2) == 0)
        // creates a new harvester with 50% chance
        brain[5].x++;
      else if ((int)random(2) == 0)
        // creates a new rocket launcher with 25% chance
        brain[5].y++;
      else
        // creates a new explorer with 25% chance
        brain[5].z++;
    }

    // creates new bullets and fafs if the stock is low and enought energy
    if ((bullets < 10) && (energy > 1000))
      newBullets(50);
    if ((bullets < 10) && (energy > 1000))
      newFafs(10);

    // if ennemy rocket launcher in the area of perception
    Robot bob = (Robot)minDist(perceiveRobots(ennemy, LAUNCHER));
    if (bob != null) {
      heading = towards(bob);
      // launch a faf if no friend robot on the trajectory...
      if (perceiveRobotsInCone(friend, heading) == null)
        launchFaf(bob);
    }
  }

  //
  // handleMessage
  // =============
  // > handle messages received since last activation 
  //
  void handleMessages() {
    Message msg;
    // for all messages
    for (int i=0; i<messages.size(); i++) {
      msg = messages.get(i);
      
      // Standard Requests
      if (msg.type == ASK_FOR_ENERGY) {
        if (energy > 1000 + msg.args[0]) {
          giveEnergy(msg.alice, msg.args[0]);
        }
      } else if (msg.type == ASK_FOR_BULLETS) {
        if (energy > 1000 + msg.args[0] * bulletCost) {
          giveBullets(msg.alice, msg.args[0]);
        }
      } 
      
      // QUESTION II.2: STRATEGIC INTELLIGENCE
      else if (msg.type == INFORM_ABOUT_TARGET) {
        // Check if the target is a BASE (Breed ID 0 is usually BASE)
        if (msg.args[2] == BASE) { 
           // Reconstruct the position
           PVector enemyBasePos = new PVector(msg.args[0], msg.args[1]);
           
           // Task II.2.b: Broadcast this info to ALL nearby friends
           ArrayList<Robot> friends = perceiveRobots(friend);
           if (friends != null) {
             for (Robot r : friends) {
               // We use INFORM_ABOUT_XYTARGET to pass coordinates
               informAboutXYTarget(r, enemyBasePos);
             }
           }
        }
      }
    }
    // clear the message queue
    flushMessages();
  }
}///////////////////////////////////////////////////////////////////////////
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
  //
  // constructor
  // ===========
  //
  RedExplorer(PVector pos, color c, ArrayList b, Team t) {
    super(pos, c, b, t);
  }

  //
  // setup
  // =====
  // > called at the creation of the agent
  //
  void setup() {
  }

  //
  // go
  // ==
  // > called at each iteration of the game
  // > defines the behavior of the agent
  //
  void go() {
    // NEW: Handle messages first to check for calls for help
    handleMessages();

    // if food to deposit or too few energy
    if ((carryingFood > 200) || (energy < 100))
      // time to go back to base (this works even after taking food from harvester)
      brain[4].x = 1;

    // depending on the state of the robot
    if (brain[4].x == 1) {
      // go back to base...
      goBackToBase();
    } else if (brain[4].x == 2) {
      // --- NEW STATE: COURIER SERVICE ---
      // We are responding to a Harvester's call (coords in brain[0])
      heading = towards(brain[0]);
      tryToMoveForward();
      
      // If we are close, we wait for the harvester to give us the food.
      // Once we have the food, the "carryingFood > 200" check at the top 
      // will automatically switch us to state 1 (Return to Base).
      if (distance(brain[0]) <= 2) {
         // Just wait here (stop moving)
      }
    } else {
      // ...or explore randomly
      randomMove(45);
    }

    // tries to localize ennemy bases
    lookForEnnemyBase();
    // inform harvesters about food sources
    driveHarvesters();
    // inform rocket launchers about targets
    driveRocketLaunchers();

    // clear the message queue
    flushMessages();
  }

  //
  // setTarget
  // =========
  // > locks a target
  //
  void setTarget(PVector p, int breed) {
    brain[0].x = p.x;
    brain[0].y = p.y;
    brain[0].z = breed;
    brain[4].y = 1;
  }

  //
  // goBackToBase
  // ============
  // > go back to the closest base, either to deposit food or to reload energy
  //
  void goBackToBase() {
    Base bob = (Base)minDist(myBases);
    if (bob != null) {
      float dist = distance(bob);

      if (dist <= 2) {
        if (energy < 500)
          askForEnergy(bob, 1500 - energy);
        // Deposit food if we have any
        if (carryingFood > 0)
          giveFood(bob, carryingFood);
          
        brain[4].x = 0;
        right(180);
      } else {
        heading = towards(bob) + random(-radians(20), radians(20));
        tryToMoveForward();
      }
    }
  }

  //
  // handleMessages (UPDATED FOR TASK II.3)
  // ==============
  //
  void handleMessages() {
     for (int i=0; i<messages.size(); i++) {
        Message msg = messages.get(i);
        // If we receive "BIN_FULL" (Type 5) from a Harvester
        if (msg.type == 5) {
           brain[0].x = msg.args[0]; // Harvester X
           brain[0].y = msg.args[1]; // Harvester Y
           brain[4].x = 2;           // Switch to "Courier" state
        }
     }
     // Note: we don't flushMessages here because go() calls it at the end
  }

  //
  // target
  // ======
  // > checks if a target has been locked
  //
  boolean target() {
    return (brain[4].y == 1);
  }

  //
  // driveHarvesters
  // ===============
  // > tell harvesters if food is localized
  //
  void driveHarvesters() {
    Burger zorg = (Burger)oneOf(perceiveBurgers());
    if (zorg != null) {
      Harvester harvey = (Harvester)oneOf(perceiveRobots(friend, HARVESTER));
      if (harvey != null)
        informAboutFood(harvey, zorg.pos);
    }
  }

  //
  // driveRocketLaunchers
  // ====================
  // > tell rocket launchers about potential targets
  //
  void driveRocketLaunchers() {
    Robot bob = (Robot)oneOf(perceiveRobots(ennemy));
    if (bob != null) {
      RocketLauncher rocky = (RocketLauncher)oneOf(perceiveRobots(friend, LAUNCHER));
      if (rocky != null)
        informAboutTarget(rocky, bob);
    }
  }

  //
  // lookForEnnemyBase
  // =================
  // > try to localize ennemy bases...
  //
  void lookForEnnemyBase() {
    Base babe = (Base)oneOf(perceiveRobots(ennemy, BASE));
    if (babe != null) {
      Explorer explo = (Explorer)oneOf(perceiveRobots(friend, EXPLORER));
      if (explo != null)
        informAboutTarget(explo, babe);
      Base basy = (Base)oneOf(perceiveRobots(friend, BASE));
      if (basy != null)
        informAboutTarget(basy, babe);
    }
  }

  //
  // tryToMoveForward
  // ================
  // > try to move forward after having checked that no obstacle is in front
  //
  void tryToMoveForward() {
    if (!freeAhead(speed))
      right(random(360));
    if (freeAhead(speed))
      forward(speed);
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

  void setup() {
  }

  void go() {
    handleMessages();

    // 1. Check for food right next to us
    Burger b = (Burger)minDist(perceiveBurgers());
    if ((b != null) && (distance(b) <= 2))
      takeFood(b);

    // 2. LOGIC: If full, try to offload, but don't freeze!
    if (carryingFood > 500) {
      // A. Call for help
      ArrayList<Robot> explorers = perceiveRobots(friend, EXPLORER);
      if (explorers != null) {
        float[] args = {pos.x, pos.y};
        for (Robot r : explorers) {
           sendMessage(r, 5, args); 
        }
      }
      
      // B. Check if courier is HERE (close range)
      Robot courier = (Robot)minDist(perceiveRobots(friend, EXPLORER));
      if (courier != null && distance(courier) <= 2) {
         giveFood(courier, carryingFood);
         return; // ONLY stop if we are actually transferring
      }
    }

    // 3. Standard Logic
    // If we have a lot of food (and no courier took it), go home yourself
    if ((carryingFood > 800) || (energy < 100)) {
       brain[4].x = 1;
    }

    if (brain[4].x == 1) {
      goBackToBase();
      // Plant seeds if rich
      if ((energy > 100) && (carryingFood > 100)) {
        Base bob = (Base)minDist(myBases);
        if (bob != null) {
          if (distance(bob) < basePerception)
            plantSeed();
        }
      }
    } else {
      goAndEat();
    }
  }

  void goBackToBase() {
    Base bob = (Base)minDist(myBases);
    if (bob != null) {
      float dist = distance(bob);
      if ((dist > basePerception) && (dist < basePerception + 1))
        dropWall();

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

  void goAndEat() {
    // Normal food finding logic
    Wall wally = (Wall)minDist(perceiveWalls());
    Base bob = (Base)minDist(myBases);
    if (bob != null) {
      float dist = distance(bob);
      if ((wally != null) && ((dist < basePerception - 1) || (dist > basePerception + 2)))
        takeWall(wally);
    }

    Burger zorg = (Burger)minDist(perceiveBurgers());
    if (zorg != null) {
      if (distance(zorg) <= 2)
        takeFood(zorg);
      else {
        heading = towards(zorg) + random(-radians(20), radians(20));
        tryToMoveForward();
      }
    } else if (brain[4].y == 1) {
      if (distance(brain[0]) > 2) {
        heading = towards(brain[0]);
        tryToMoveForward();
      } else
        brain[4].y = 0;
    } else {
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
  //
  // constructor
  // ===========
  //
  RedRocketLauncher(PVector pos, color c, ArrayList b, Team t) {
    super(pos, c, b, t);
  }

  //
  // setup
  // =====
  // > called at the creation of the agent
  //
  void setup() {
  }

  //
  // go
  // ==
  // > called at each iteration of the game
  // > defines the behavior of the agent
  //
  void go() {
    // QUESTION II.1.a: Process messages to find targets
    handleMessages();

    // if no energy or no bullets
    if ((energy < 100) || (bullets == 0))
      // go back to the base
      brain[4].x = 1;

    if (brain[4].x == 1) {
      // if in "go back to base" mode
      goBackToBase();
    } else {
      // try to find a target visually (in case no message was received)
      selectTarget();
      
      // if target identified (either via vision or message)
      if (target()) {
        // QUESTION II.1.b: Move towards the target
        heading = towards(brain[0]);
        tryToMoveForward();
        
        // shoot on the target
        launchBullet(heading);
      } else {
        // else explore randomly
        randomMove(45);
      }
    }
  }

  //
  // handleMessages (ADDED FOR QUESTION II.1.a)
  // ==============
  // > check if an explorer sent a target location
  //
  void handleMessages() {
    for (int i = 0; i < messages.size(); i++) {
      Message msg = messages.get(i);
      if (msg.type == INFORM_ABOUT_TARGET) {
        // Record the position and breed of the target from the message
        brain[0].x = msg.args[0];
        brain[0].y = msg.args[1];
        brain[0].z = msg.args[2];
        // Lock the target flag
        brain[4].y = 1;
      }
    }
    flushMessages();
  }

  //
  // selectTarget
  // ============
  // > try to localize a target
  //
  void selectTarget() {
    // look for the closest ennemy robot
    Robot bob = (Robot)minDist(perceiveRobots(ennemy));
    if (bob != null) {
      // if one found, record the position and breed of the target
      brain[0].x = bob.pos.x;
      brain[0].y = bob.pos.y;
      brain[0].z = bob.breed;
      // locks the target
      brain[4].y = 1;
    } 
    // Note: We removed the "else brain[4].y = 0" here so we don't 
    // forget a target received by message just because we don't see it right now.
  }

  //
  // target
  // ======
  // > checks if a target has been locked
  //
  // output
  // ------
  // > true if target locket / false if not
  //
  boolean target() {
    return (brain[4].y == 1);
  }

  //
  // goBackToBase
  // ============
  // > go back to the closest base
  //
  void goBackToBase() {
    // look for closest base
    Base bob = (Base)minDist(myBases);
    if (bob != null) {
      // if there is one, compute its distance
      float dist = distance(bob);

      if (dist <= 2) {
        // if next to the base
        if (energy < 500)
          // if energy low, ask for some energy
          askForEnergy(bob, 1500 - energy);
        // go back to "exploration" mode
        brain[4].x = 0;
        // make a half turn
        right(180);
      } else {
        // if not next to the base, head towards it... 
        heading = towards(bob) + random(-radians(20), radians(20));
        // ...and try to move forward
        tryToMoveForward();
      }
    }
  }

  //
  // tryToMoveForward
  // ================
  // > try to move forward after having checked that no obstacle is in front
  //
  void tryToMoveForward() {
    // if there is an obstacle ahead, rotate randomly
    if (!freeAhead(speed))
      right(random(360));

    // if there is no obstacle ahead, move forward at full speed
    if (freeAhead(speed))
      forward(speed);
  }
}
