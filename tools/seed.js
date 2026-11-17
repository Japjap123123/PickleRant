/**
 * ============================================================================
 * PICKLERANT - ONE-TIME SUPABASE SEED SCRIPT (Phase M7)
 * ============================================================================
 * Runs locally on your computer using Node.js (Node 18+ built-in fetch).
 * Reads SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY from `.env.seed`.
 *
 * SECURITY REMINDER:
 * - NEVER commit `.env.seed` to git.
 * - NEVER put `SUPABASE_SERVICE_ROLE_KEY` in the Flutter app or `.env`.
 *
 * Usage:
 *   node tools/seed.js
 * ============================================================================
 */

const fs = require('fs');
const path = require('path');

// ============================================================================
// 1. CONFIGURABLE DEMO PASSWORDS
// (Defaults match the Quick Demo Login chips on the Flutter LoginScreen)
// ============================================================================
const PASSWORDS = {
  admin: 'Admin123!',
  moderator: 'Mod12345!',
  user: 'User1234!',
};

// ============================================================================
// 2. LOAD .env.seed
// ============================================================================
function loadEnvSeed() {
  const envPath = path.resolve(__dirname, '..', '.env.seed');
  if (!fs.existsSync(envPath)) {
    console.error('❌ Error: `.env.seed` file not found in project root.');
    console.error('   Create `.env.seed` with SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY.');
    process.exit(1);
  }

  const content = fs.readFileSync(envPath, 'utf8');
  const env = {};
  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eqIdx = line.indexOf('=');
    if (eqIdx === -1) continue;
    const key = line.slice(0, eqIdx).trim();
    const val = line.slice(eqIdx + 1).trim().replace(/^['"]|['"]$/g, '');
    env[key] = val;
  }

  const url = env.SUPABASE_URL;
  const serviceRoleKey = env.SUPABASE_SERVICE_ROLE_KEY;

  if (!url || !serviceRoleKey || serviceRoleKey.includes('PASTE_YOUR') || serviceRoleKey.includes('your-service-role')) {
    console.error('❌ Error: SUPABASE_URL and a valid SUPABASE_SERVICE_ROLE_KEY must be set in `.env.seed`.');
    process.exit(1);
  }

  if (serviceRoleKey.startsWith('sb_publishable_')) {
    console.error('❌ Error: You placed the publishable (anon) key in `.env.seed`.');
    console.error('   `tools/seed.js` requires the secret `service_role` key (or `sb_secret_...`) from Supabase Dashboard -> Project Settings -> API.');
    process.exit(1);
  }

  return {
    supabaseUrl: url.replace(/\/+$/, ''),
    serviceRoleKey,
  };
}

// Deterministic UUID helper so rant_001 -> 00000000-0000-4000-8000-000000000001
function makeUuid(prefixNum, index) {
  const p = String(prefixNum).padStart(4, '0');
  const i = String(index).padStart(12, '0');
  return `00000000-${p}-4000-8000-${i}`;
}

function hoursAgo(h) {
  return new Date(Date.now() - h * 3600 * 1000).toISOString();
}

function daysAgo(d, extraHours = 0) {
  return new Date(Date.now() - (d * 24 + extraHours) * 3600 * 1000).toISOString();
}

function daysFromNow(d) {
  return new Date(Date.now() + d * 24 * 3600 * 1000).toISOString();
}

async function main() {
  const { supabaseUrl, serviceRoleKey } = loadEnvSeed();

  const headers = {
    apikey: serviceRoleKey,
    Authorization: `Bearer ${serviceRoleKey}`,
    'Content-Type': 'application/json',
  };

  async function apiRequest(endpoint, options = {}) {
    const res = await fetch(`${supabaseUrl}${endpoint}`, {
      ...options,
      headers: {
        ...headers,
        ...(options.headers || {}),
      },
    });
    const text = await res.text();
    let json = null;
    try {
      json = text ? JSON.parse(text) : null;
    } catch (_) {
      json = text;
    }
    if (!res.ok) {
      throw new Error(`HTTP ${res.status} on ${endpoint}: ${typeof json === 'string' ? json : JSON.stringify(json)}`);
    }
    return json;
  }

  console.log('🏓 Picklerant Supabase Seeder starting...');

  // ==========================================================================
  // STEP 1: CHECK IF ALREADY FULLY SEEDED (SAFE TO RUN ONLY ONCE)
  // ==========================================================================
  const existingUsersRes = await apiRequest('/auth/v1/admin/users?page=1&per_page=100');
  const existingUsers = existingUsersRes.users || [];
  const existingRantCheck = await apiRequest(`/rest/v1/rants?id=eq.${makeUuid(1, 1)}&select=id`);

  if (
    existingUsers.some((u) => (u.email || '').toLowerCase() === 'admin@picklerant.com') &&
    Array.isArray(existingRantCheck) &&
    existingRantCheck.length > 0
  ) {
    console.log('✅ Seed data (admin@picklerant.com and 28 rants) already exists in Supabase.');
    console.log('   Skipping seed so existing data is not duplicated.');
    return;
  }

  // ==========================================================================
  // STEP 2: CREATE DEMO ACCOUNTS VIA SUPABASE AUTH ADMIN API
  // ==========================================================================
  const demoAccounts = [
    {
      key: 'admin',
      email: 'admin@picklerant.com',
      password: PASSWORDS.admin,
      username: 'pickle_czar',
      role: 'admin',
      skill_level: 'Pro',
      favorite_paddle: 'Selkirk Vanguard Power Air',
      home_court: 'Pecan Grove Pickleball Center',
      bio: 'Supreme commissioner of Picklerant courts. Keep it in the kitchen.',
      strikes: 0,
      status: 'active',
      suspended_until: null,
      approved_rant_count: 15,
      created_at: daysAgo(60),
    },
    {
      key: 'mod1',
      email: 'mod1@picklerant.com',
      password: PASSWORDS.moderator,
      username: 'court_judge',
      role: 'moderator',
      skill_level: 'Advanced',
      favorite_paddle: 'Joola Perseus 3S',
      home_court: 'Sunset Park Courts',
      bio: 'Zero tolerance for foot faults and phantom line calls.',
      strikes: 0,
      status: 'active',
      suspended_until: null,
      approved_rant_count: 9,
      created_at: daysAgo(45),
    },
    {
      key: 'mod2',
      email: 'mod2@picklerant.com',
      password: PASSWORDS.moderator,
      username: 'kitchen_police',
      role: 'moderator',
      skill_level: 'Advanced',
      favorite_paddle: 'CRBN 1X Power Series',
      home_court: 'Metro Sports Complex',
      bio: 'Step into the NVZ on a volley and I will blow the whistle.',
      strikes: 0,
      status: 'active',
      suspended_until: null,
      approved_rant_count: 8,
      created_at: daysAgo(40),
    },
    {
      key: 'user1',
      email: 'dink@picklerant.com',
      password: PASSWORDS.user,
      username: 'dink_master',
      role: 'user',
      skill_level: 'Pro',
      favorite_paddle: 'Paddletek Bantam TKO-CX',
      home_court: 'Memorial Park Courts',
      bio: 'Resetting bangers since 2018. DUPR 5.2.',
      strikes: 0,
      status: 'active',
      suspended_until: null,
      approved_rant_count: 12,
      created_at: daysAgo(35),
    },
    {
      key: 'user2',
      email: 'bill@picklerant.com',
      password: PASSWORDS.user,
      username: 'banger_bill',
      role: 'user',
      skill_level: 'Advanced',
      favorite_paddle: 'Gearbox Pro Power Elongated',
      home_court: 'Eastside Rec Center',
      bio: 'Drive every ball. Speedups are a lifestyle.',
      strikes: 2, // 2 strikes - one away from suspension
      status: 'active',
      suspended_until: null,
      approved_rant_count: 7,
      created_at: daysAgo(30),
    },
    {
      key: 'user3',
      email: 'sam@picklerant.com',
      password: PASSWORDS.user,
      username: 'salty_sam',
      role: 'user',
      skill_level: 'Intermediate',
      favorite_paddle: 'Engage Pursuit Pro EX',
      home_court: 'Sunset Park Courts',
      bio: 'Every call against me was clearly inside the line.',
      strikes: 3,
      status: 'suspended', // Currently suspended for 7 days
      suspended_until: daysFromNow(7),
      approved_rant_count: 4,
      created_at: daysAgo(28),
    },
    {
      key: 'user4',
      email: 'reese@picklerant.com',
      password: PASSWORDS.user,
      username: 'rookie_reese',
      role: 'user',
      skill_level: 'Beginner',
      favorite_paddle: 'Franklin Sports Wooden Starter',
      home_court: 'Community Center Gym',
      bio: 'Brand new to pickleball! Just bought a wooden paddle at Walmart.',
      strikes: 0,
      status: 'active',
      suspended_until: null,
      approved_rant_count: 0, // Brand-new user with 0 approved rants (trust rule)
      created_at: daysAgo(2),
    },
    {
      key: 'user5',
      email: 'val@picklerant.com',
      password: PASSWORDS.user,
      username: 'volley_val',
      role: 'user',
      skill_level: 'Intermediate',
      favorite_paddle: 'Six Zero Double Black Diamond',
      home_court: 'Pecan Grove Pickleball Center',
      bio: 'Scorpion counter specialist. Love high energy doubles.',
      strikes: 0,
      status: 'active',
      suspended_until: null,
      approved_rant_count: 6,
      created_at: daysAgo(20),
    },
  ];

  const userIds = {};

  console.log('👤 Creating / verifying 8 demo accounts via Auth Admin API...');
  for (const acc of demoAccounts) {
    const existing = existingUsers.find(
      (u) => (u.email || '').toLowerCase() === acc.email.toLowerCase()
    );

    let uid;
    if (existing) {
      uid = existing.id;
    } else {
      const created = await apiRequest('/auth/v1/admin/users', {
        method: 'POST',
        body: JSON.stringify({
          email: acc.email,
          password: acc.password,
          email_confirm: true,
          user_metadata: {
            username: acc.username,
            skill_level: acc.skill_level,
            favorite_paddle: acc.favorite_paddle,
            home_court: acc.home_court,
            bio: acc.bio,
          },
        }),
      });
      uid = created.id;
    }

    userIds[acc.key] = uid;

    // Update profile with exact role, status, strikes, suspended_until, approved_rant_count
    await apiRequest(`/rest/v1/profiles?id=eq.${uid}`, {
      method: 'PATCH',
      headers: { Prefer: 'return=minimal' },
      body: JSON.stringify({
        username: acc.username,
        role: acc.role,
        skill_level: acc.skill_level,
        favorite_paddle: acc.favorite_paddle,
        home_court: acc.home_court,
        bio: acc.bio,
        strikes: acc.strikes,
        status: acc.status,
        suspended_until: acc.suspended_until,
        approved_rant_count: acc.approved_rant_count,
        created_at: acc.created_at,
      }),
    });

    console.log(`   ✔ Created ${acc.username} (${acc.email}) [role=${acc.role}, status=${acc.status}, strikes=${acc.strikes}]`);
  }

  // ==========================================================================
  // STEP 3: INSERT 28 RANTS ACROSS ALL MOODS & CATEGORIES
  // ==========================================================================
  const rants = [
    {
      id: makeUuid(1, 1),
      author_id: userIds.user1,
      title: 'The Phantom Line Call at Memorial Park Courts',
      body: 'Down 9-10 in a competitive DUPR match. I hit a gorgeous third shot drop that kissed the sideline white paint. Chalk literally flew into the air! My opponent casually yells OUT while looking at his watch. Even his own partner looked embarrassed! When did honesty leave rec pickleball?',
      mood_tag: 'Salty',
      category: 'Line Disputes',
      intensity: 5,
      court_name: 'Memorial Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(1, 4),
    },
    {
      id: makeUuid(1, 2),
      author_id: userIds.user5,
      title: 'Hit my first legal Erne in an open tournament!',
      body: 'Been drilling the jump timing for six straight weeks. In game 3 of the semi-finals, opponent kept floating soft dinks crosscourt. I timed the leap, stayed 4 inches clear of the NVZ sideline, and put the ball away at a 90 degree angle! The whole crowd roared!',
      mood_tag: 'Victory',
      category: 'Tournament Stories',
      intensity: 4,
      court_name: 'Pecan Grove Pickleball Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(2, 3),
    },
    {
      id: makeUuid(1, 3),
      author_id: userIds.user2,
      title: 'My partner thought "Kitchen" was just court snack bar',
      body: 'Brought my coworker to play his first game today. I kept yelling "Stay out of the kitchen!" He stopped mid-point, walked off the baseline, and asked where the smoothies were located. We lost 11-1 but I have not laughed this hard in years.',
      mood_tag: 'Funny',
      category: 'Kitchen Violations',
      intensity: 2,
      court_name: 'Eastside Rec Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(2, 8),
    },
    {
      id: makeUuid(1, 4),
      author_id: userIds.user3,
      title: 'People bringing $300 unapproved paddles to friendly open play',
      body: 'If you need a Gen 3 delaminated thermoformed paddle with 100 grit surface grit just to beat senior citizens at 7 AM open play, you need a new hobby. We tested his paddle deflection and it sounded like a shotgun blast on every volley. Have some shame.',
      mood_tag: 'Drama',
      category: 'Paddle Drama',
      intensity: 5,
      court_name: 'Sunset Park Courts',
      status: 'approved',
      is_anonymous: true, // Anonymous rant
      flagged_off_topic: false,
      created_at: daysAgo(3, 2),
    },
    {
      id: makeUuid(1, 5),
      author_id: userIds.mod1,
      title: 'PSA: Wash your grip and replace your edge guard tape',
      body: 'Saw someone lose their paddle during a fast kitchen firefight today because their overgrip was practically disintegrating into black dust. A $3 roll of overgrip will save your partner a trip to urgent care. Check your gear before stepping onto court.',
      mood_tag: 'Gear',
      category: 'Paddle Drama',
      intensity: 3,
      court_name: 'Sunset Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(3, 10),
    },
    {
      id: makeUuid(1, 6),
      author_id: userIds.user5,
      title: 'How do you handle a partner who poaches every single third shot?',
      body: 'Playing mixed doubles with a player who runs from right court all the way across my face to hit a backhand volley drop into the net on my forehand ball. I tried polite court communication, but they insisted "aggressive stacking wins games". Any tips?',
      mood_tag: 'Question',
      category: 'Partner Problems',
      intensity: 3,
      court_name: 'Pecan Grove Pickleball Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(4),
    },
    {
      id: makeUuid(1, 7),
      author_id: userIds.user1,
      title: 'Dead spots near the center net strap at Eastside',
      body: 'Court 4 has a massive asphalt crack 2 feet behind the kitchen line. If the ball hits it during a soft dink rally, it shoots left at 45 degrees. City parks department has had work orders pending since August. Can we get real court maintenance?',
      mood_tag: 'Salty',
      category: 'Court Conditions',
      intensity: 4,
      court_name: 'Eastside Rec Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(4, 6),
    },
    {
      id: makeUuid(1, 8),
      author_id: userIds.user5,
      title: 'Shoutout to the 80-year-old duo teaching high school kids',
      body: 'Watched two seasoned veterans spend two hours this morning teaching young beginners how to drop third shots and respect the kitchen line. No condescension, just pure love for pickleball. This is why our community is unmatched.',
      mood_tag: 'Victory',
      category: 'Good Vibes',
      intensity: 1,
      court_name: 'Pecan Grove Pickleball Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(5),
    },
    {
      id: makeUuid(1, 9),
      author_id: userIds.user2,
      title: 'Calling a ball out while the opponent is mid-swing',
      body: 'Rule 6.D.8: Partner communication is allowed, but yelling OUT while your opponents are making their volley play is distraction interference! We had to call over a tournament director because guy claimed he was just "predicting the ball trajectory".',
      mood_tag: 'Salty',
      category: 'Bad Calls',
      intensity: 5,
      court_name: 'Metro Sports Complex',
      status: 'approved',
      is_anonymous: true, // Anonymous rant
      flagged_off_topic: false,
      created_at: daysAgo(5, 4),
    },
    {
      id: makeUuid(1, 10),
      author_id: userIds.mod2,
      title: 'Your momentum carried you into the kitchen. That is a fault!',
      body: 'Reminder: Even if you strike the ball legally out of the air while standing behind the line, if your post-swing momentum causes your hat, paddle, shoe toe, or sweat band to touch the NVZ or its border line, IT IS A FAULT. Stop arguing physics.',
      mood_tag: 'Drama',
      category: 'Kitchen Violations',
      intensity: 4,
      court_name: 'Sunset Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(6),
    },
    {
      id: makeUuid(1, 11),
      author_id: userIds.user2,
      title: 'Speeding up dead off-the-bounce dinks is not a crime',
      body: 'People at my club complain when I speed up off an ankle-high bounce. If you are not ready for a chest-high volley at the kitchen, work on your hands speed! This is competitive pickleball, not afternoon croquet.',
      mood_tag: 'Salty',
      category: 'Partner Problems',
      intensity: 4,
      court_name: 'Eastside Rec Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(6, 12),
    },
    {
      id: makeUuid(1, 12),
      author_id: userIds.user1,
      title: 'Double paddle clash cracked both our frames on game point',
      body: 'Both of us yelled "MINE!" at the exact microsecond for a high pop-up down the center T. We converged like two freight trains and smashed our paddles together so hard both graphite faces shattered. Ball gently drifted into the net. We both collapsed laughing.',
      mood_tag: 'Funny',
      category: 'Partner Problems',
      intensity: 3,
      court_name: 'Memorial Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(7),
    },
    {
      id: makeUuid(1, 13),
      author_id: userIds.user5,
      title: 'Surviving the 4-hour rain delay to take Bronze in Mixed 4.0',
      body: 'Sitting on wet bleachers waiting for courts to dry with leaf blowers tested every ounce of mental stamina. We came back from 3-8 in the tiebreaker by grinding 25-ball dink rallies. My legs are jelly but the medal is shiny!',
      mood_tag: 'Victory',
      category: 'Tournament Stories',
      intensity: 3,
      court_name: 'Metro Sports Complex',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(8),
    },
    {
      id: makeUuid(1, 14),
      author_id: userIds.user3,
      title: 'The reverse overturn on court 2',
      body: 'Server called his own ball out, then his partner called it in, then they debated for 3 minutes and decided to replay the point because "nobody is sure". In pickleball rules, if there is doubt, the ball is IN! Why is this so hard?',
      mood_tag: 'Salty',
      category: 'Line Disputes',
      intensity: 4,
      court_name: 'Sunset Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(9),
    },
    {
      id: makeUuid(1, 15),
      author_id: userIds.user5,
      title: '14mm vs 16mm core paddle for third shot drop consistency?',
      body: 'Currently playing with a stiff 14mm paddle and my soft drops keep popping up 6 inches too high. Thinking about switching to a 16mm or adding lead tape to 3 and 9 oclock positions. What do control players recommend?',
      mood_tag: 'Question',
      category: 'Paddle Drama',
      intensity: 2,
      court_name: 'Pecan Grove Pickleball Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(10),
    },
    {
      id: makeUuid(1, 16),
      author_id: userIds.user4,
      title: 'My first day holding a pickleball paddle!',
      body: 'Everyone at the community courts was super welcoming. I had trouble serving underhand at first, but someone showed me the legal waistline arc rule. Can not wait to practice more dinks tomorrow!',
      mood_tag: 'Victory',
      category: 'Good Vibes',
      intensity: 1,
      court_name: 'Community Center Gym',
      status: 'pending', // Pending due to new user trust rule (0/3 approved)
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: hoursAgo(5),
    },
    {
      id: makeUuid(1, 17),
      author_id: userIds.user2,
      title: 'Best tacos in downtown after a long workout',
      body: 'Anyone know if that food truck on 5th street is still open on Thursday nights? Looking for good salsa and burritos after intense sweat sessions.',
      mood_tag: 'Question',
      category: 'Good Vibes',
      intensity: 1,
      court_name: 'Eastside Rec Center',
      status: 'pending', // Pending due to off-topic keyword flag
      is_anonymous: false,
      flagged_off_topic: true,
      created_at: hoursAgo(8),
    },
    {
      id: makeUuid(1, 18),
      author_id: userIds.user4,
      title: 'What shoes are safe for outdoor tennis court surfaces?',
      body: 'I rolled my ankle slightly wearing running shoes on the court during a side-to-side volley rally. An intermediate player told me running shoes have high grip edges that catch. What court shoes do you suggest?',
      mood_tag: 'Question',
      category: 'Court Conditions',
      intensity: 2,
      court_name: 'Community Center Gym',
      status: 'pending', // Pending due to new user trust rule
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: hoursAgo(3),
    },
    {
      id: makeUuid(1, 19),
      author_id: userIds.user3,
      title: 'Court 1 referee is a blind cheat and should be fired',
      body: 'I screamed at the tournament referee for calling my erne illegal. He stole my medal and I hope his car gets towed! Complete incompetence and corruption!',
      mood_tag: 'Salty',
      category: 'Line Disputes',
      intensity: 5,
      court_name: 'Sunset Park Courts',
      status: 'removed',
      removal_reason: 'Harassment of tournament officials and unsportsmanlike hostility.',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(12),
    },
    {
      id: makeUuid(1, 20),
      author_id: userIds.user2,
      title: 'Discount crypto trading bots for pickleball enthusiasts',
      body: 'Earn 500 dollars a day while you play tournaments! Visit my affiliate link to buy tokens and automated crypto trading signals right now!',
      mood_tag: 'Gear',
      category: 'Good Vibes',
      intensity: 1,
      court_name: 'Eastside Rec Center',
      status: 'removed',
      removal_reason: 'Commercial spam and unauthorized solicitation.',
      is_anonymous: false,
      flagged_off_topic: true,
      created_at: daysAgo(15),
    },
    {
      id: makeUuid(1, 21),
      author_id: userIds.user2,
      title: 'If you lob seniors into the sun you have zero honor',
      body: 'Watched a pair of 20-year-olds repeatedly lob high rainbow shots directly into the blinding afternoon sun against players with bifocals. Technically legal, morally reprehensible. Play real kitchen dinks instead of trick shots!',
      mood_tag: 'Drama',
      category: 'Bad Calls',
      intensity: 4,
      court_name: 'Eastside Rec Center',
      status: 'approved', // Live with open report
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(1, 10),
    },
    {
      id: makeUuid(1, 22),
      author_id: userIds.admin,
      title: 'Annual Citywide Charity DUPR Scramble announced!',
      body: 'Registration opens this Saturday at Pecan Grove. All skill levels welcome from beginner 2.5 to open pro bracket. Proceeds go to upgrading lighting on public courts across the district. Lets pack the sidelines!',
      mood_tag: 'Victory',
      category: 'Tournament Stories',
      intensity: 2,
      court_name: 'Pecan Grove Pickleball Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(11),
    },
    {
      id: makeUuid(1, 23),
      author_id: userIds.user1,
      title: 'The miraculous baseline recovery that never was',
      body: 'My deep topspin serve landed squarely inside the baseline. Opponent waited until my partner hit the return, saw his own shot was going out, and belatedly held up his finger saying my serve was out. The delay is what stings!',
      mood_tag: 'Salty',
      category: 'Line Disputes',
      intensity: 4,
      court_name: 'Memorial Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(13),
    },
    {
      id: makeUuid(1, 24),
      author_id: userIds.user5,
      title: 'He licked his paddle face to check texture grit',
      body: 'We had a player inspect his opponents paddle at the net before the match, and he literally licked his thumb and ran it across the paddle face to see if it had spray grit. We were speechless. Bring a magnifying glass next time!',
      mood_tag: 'Funny',
      category: 'Paddle Drama',
      intensity: 2,
      court_name: 'Sunset Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(14),
    },
    {
      id: makeUuid(1, 25),
      author_id: userIds.user2,
      title: 'Leaf blowers at 6:45 AM during dawn shootouts',
      body: 'Groundskeeper fired up a 120-decibel industrial gas leaf blower 5 feet behind our baseline while we were in the middle of a 30-shot dink rally. Could not hear score calls, out calls, or my own thoughts. Respect the morning players!',
      mood_tag: 'Salty',
      category: 'Court Conditions',
      intensity: 3,
      court_name: 'Eastside Rec Center',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(16),
    },
    {
      id: makeUuid(1, 26),
      author_id: userIds.user1,
      title: 'Best drill to practice around the post ATP angles?',
      body: 'Every time I pull an opponent wide and get pushed out of bounds, I hesitate on the around-the-post swing and hit the net post cable. Is it better to slice low or hit flat topspin on an ATP?',
      mood_tag: 'Question',
      category: 'Good Vibes',
      intensity: 2,
      court_name: 'Memorial Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(18),
    },
    {
      id: makeUuid(1, 27),
      author_id: userIds.user1,
      title: 'Witnessed an authentic Golden Pickle today!',
      body: 'Court 1 open play. First server stepped up, hit 11 unreturnable dipping serves and baseline third drops in a row. Opponents never got a side out or single point. 11-0 in 6 minutes flat. Legendary.',
      mood_tag: 'Victory',
      category: 'Good Vibes',
      intensity: 3,
      court_name: 'Memorial Park Courts',
      status: 'approved',
      is_anonymous: false,
      flagged_off_topic: false,
      created_at: daysAgo(21),
    },
    {
      id: makeUuid(1, 28),
      author_id: userIds.user5,
      title: 'Partner keeps giving me unsolicited coaching after EVERY point',
      body: 'I miss one backhand dink into the tape and my partner proceeds to lecture me for 45 seconds on wrist pronation. We are playing rec paddle stack, not Olympic qualifiers! Just tap paddles and play the next point.',
      mood_tag: 'Drama',
      category: 'Partner Problems',
      intensity: 4,
      court_name: 'Pecan Grove Pickleball Center',
      status: 'approved',
      is_anonymous: true, // Anonymous rant
      flagged_off_topic: false,
      created_at: daysAgo(22),
    },
  ];

  console.log('📝 Inserting 28 pickleball rants...');
  await apiRequest('/rest/v1/rants', {
    method: 'POST',
    headers: { Prefer: 'return=minimal' },
    body: JSON.stringify(
      rants.map((r) => ({
        id: r.id,
        author_id: r.author_id,
        title: r.title,
        body: r.body,
        mood_tag: r.mood_tag,
        category: r.category,
        intensity: r.intensity,
        court_name: r.court_name || null,
        image_url: null,
        status: r.status,
        removal_reason: r.removal_reason || null,
        is_anonymous: Boolean(r.is_anonymous),
        flagged_off_topic: Boolean(r.flagged_off_topic),
        created_at: r.created_at,
        updated_at: r.created_at,
      }))
    ),
  });
  console.log('   ✔ Inserted 28 rants.');

  // ==========================================================================
  // STEP 4: INSERT THREADED COMMENTS & REPLIES
  // ==========================================================================
  const comments = [
    {
      id: makeUuid(2, 1),
      rant_id: makeUuid(1, 1),
      author_id: userIds.user5,
      parent_comment_id: null,
      body: 'I was on Court 3 and saw that ball! It caught at least an inch of the sideline paint. Complete robbery.',
      status: 'visible',
      created_at: hoursAgo(22),
    },
    {
      id: makeUuid(2, 2),
      rant_id: makeUuid(1, 1),
      author_id: userIds.mod1,
      parent_comment_id: makeUuid(2, 1),
      body: 'Remember Rule 6.D: if you are not 100% sure the ball was out, the call MUST be in favor of the opponent.',
      status: 'visible',
      created_at: hoursAgo(20),
    },
    {
      id: makeUuid(2, 3),
      rant_id: makeUuid(1, 1),
      author_id: userIds.user2,
      parent_comment_id: null,
      body: 'This is why I just drive the ball at their chest instead of hitting the sidelines. No line call needed!',
      status: 'visible',
      created_at: hoursAgo(18),
    },
    {
      id: makeUuid(2, 4),
      rant_id: makeUuid(1, 2),
      author_id: userIds.user1,
      parent_comment_id: null,
      body: 'Huge milestone! Hitting a clean Erne in tournament conditions is one of the best feelings in the game.',
      status: 'visible',
      created_at: daysAgo(1, 22),
    },
    {
      id: makeUuid(2, 5),
      rant_id: makeUuid(1, 2),
      author_id: userIds.user4,
      parent_comment_id: makeUuid(2, 4),
      body: 'What is an Erne? Still learning the vocabulary!',
      status: 'visible',
      created_at: daysAgo(1, 15),
    },
    {
      id: makeUuid(2, 6),
      rant_id: makeUuid(1, 2),
      author_id: userIds.user1,
      parent_comment_id: makeUuid(2, 5),
      body: 'Check the glossary tab! It is jumping outside the kitchen sideline to volley a ball legally before it bounces.',
      status: 'visible',
      created_at: daysAgo(1, 12),
    },
    {
      id: makeUuid(2, 7),
      rant_id: makeUuid(1, 4),
      author_id: userIds.mod2,
      parent_comment_id: null,
      body: 'We are instituting random paddle testing for upcoming club league nights. Illegal grit will be barred.',
      status: 'visible',
      created_at: daysAgo(2, 20),
    },
    {
      id: makeUuid(2, 8),
      rant_id: makeUuid(1, 21),
      author_id: userIds.user3,
      parent_comment_id: null,
      body: 'Wear polarized sunglasses and adjust your court positioning. Lobs are a standard pickleball shot.',
      status: 'visible',
      created_at: hoursAgo(8),
    },
  ];

  console.log('💬 Inserting comments and replies...');
  // Insert parent comments first, then replies so FK parent_comment_id is satisfied
  for (const c of comments) {
    await apiRequest('/rest/v1/comments', {
      method: 'POST',
      headers: { Prefer: 'return=minimal' },
      body: JSON.stringify(c),
    });
  }
  console.log(`   ✔ Inserted ${comments.length} comments.`);

  // ==========================================================================
  // STEP 5: INSERT REACTIONS
  // ==========================================================================
  const reactions = [
    { rant_id: makeUuid(1, 1), user_id: userIds.user5, type: 'same' },
    { rant_id: makeUuid(1, 1), user_id: userIds.user2, type: 'pickle_power' },
    { rant_id: makeUuid(1, 1), user_id: userIds.mod1, type: 'paddle_down' },
    { rant_id: makeUuid(1, 1), user_id: userIds.admin, type: 'same' },
    { rant_id: makeUuid(1, 2), user_id: userIds.user1, type: 'pickle_power' },
    { rant_id: makeUuid(1, 2), user_id: userIds.user5, type: 'pickle_power' },
    { rant_id: makeUuid(1, 2), user_id: userIds.admin, type: 'pickle_power' },
    { rant_id: makeUuid(1, 3), user_id: userIds.user1, type: 'haha' },
    { rant_id: makeUuid(1, 3), user_id: userIds.user5, type: 'haha' },
    { rant_id: makeUuid(1, 3), user_id: userIds.mod2, type: 'haha' },
    { rant_id: makeUuid(1, 4), user_id: userIds.mod1, type: 'same' },
    { rant_id: makeUuid(1, 4), user_id: userIds.user1, type: 'same' },
    { rant_id: makeUuid(1, 4), user_id: userIds.user2, type: 'paddle_down' },
    { rant_id: makeUuid(1, 7), user_id: userIds.user2, type: 'same' },
    { rant_id: makeUuid(1, 8), user_id: userIds.admin, type: 'pickle_power' },
    { rant_id: makeUuid(1, 10), user_id: userIds.mod1, type: 'pickle_power' },
    { rant_id: makeUuid(1, 21), user_id: userIds.user5, type: 'same' },
  ];

  console.log('⚡ Inserting reactions...');
  await apiRequest('/rest/v1/reactions', {
    method: 'POST',
    headers: { Prefer: 'return=minimal' },
    body: JSON.stringify(
      reactions.map((rx, idx) => ({
        id: makeUuid(3, idx + 1),
        ...rx,
        created_at: hoursAgo(12),
      }))
    ),
  });
  console.log(`   ✔ Inserted ${reactions.length} reactions.`);

  // ==========================================================================
  // STEP 6: INSERT BOOKMARKS
  // ==========================================================================
  const bookmarks = [
    { user_id: userIds.user1, rant_id: makeUuid(1, 2), created_at: hoursAgo(10) },
    { user_id: userIds.user1, rant_id: makeUuid(1, 8), created_at: hoursAgo(10) },
    { user_id: userIds.user5, rant_id: makeUuid(1, 1), created_at: hoursAgo(10) },
    { user_id: userIds.user5, rant_id: makeUuid(1, 5), created_at: hoursAgo(10) },
  ];

  console.log('🔖 Inserting bookmarks...');
  await apiRequest('/rest/v1/bookmarks', {
    method: 'POST',
    headers: { Prefer: 'return=minimal' },
    body: JSON.stringify(bookmarks),
  });
  console.log(`   ✔ Inserted ${bookmarks.length} bookmarks.`);

  // ==========================================================================
  // STEP 7: INSERT REPORTS
  // ==========================================================================
  const reports = [
    {
      id: makeUuid(4, 1),
      reporter_id: userIds.user5,
      target_type: 'rant',
      target_id: makeUuid(1, 21),
      reason: 'offensive',
      note: 'Calling out players and accusing them of lack of honor.',
      status: 'open',
      created_at: hoursAgo(4),
    },
    {
      id: makeUuid(4, 2),
      reporter_id: userIds.mod1,
      target_type: 'rant',
      target_id: makeUuid(1, 17),
      reason: 'off_topic',
      note: 'Rant is about downtown taco trucks with zero pickleball content.',
      status: 'open',
      created_at: hoursAgo(7),
    },
  ];

  console.log('🚩 Inserting reports...');
  await apiRequest('/rest/v1/reports', {
    method: 'POST',
    headers: { Prefer: 'return=minimal' },
    body: JSON.stringify(reports),
  });
  console.log(`   ✔ Inserted ${reports.length} reports.`);

  // ==========================================================================
  // STEP 8: INSERT MODERATION LOGS
  // ==========================================================================
  const logs = [
    {
      id: makeUuid(5, 1),
      moderator_id: userIds.mod1,
      action: 'remove',
      target_user_id: userIds.user3,
      target_type: 'rant',
      target_id: makeUuid(1, 19),
      reason: 'Targeted harassment of tournament official.',
      created_at: daysAgo(12),
    },
    {
      id: makeUuid(5, 2),
      moderator_id: userIds.mod1,
      action: 'strike',
      target_user_id: userIds.user3,
      target_type: 'user',
      target_id: userIds.user3,
      reason: 'Strike 3 issued: automatic 7-day court suspension.',
      created_at: daysAgo(12),
    },
    {
      id: makeUuid(5, 3),
      moderator_id: userIds.mod2,
      action: 'remove',
      target_user_id: userIds.user2,
      target_type: 'rant',
      target_id: makeUuid(1, 20),
      reason: 'Commercial bot crypto spam.',
      created_at: daysAgo(15),
    },
    {
      id: makeUuid(5, 4),
      moderator_id: userIds.mod2,
      action: 'strike',
      target_user_id: userIds.user2,
      target_type: 'user',
      target_id: userIds.user2,
      reason: 'Strike 2 issued: final warning before suspension.',
      created_at: daysAgo(15),
    },
  ];

  console.log('🛡️ Inserting moderation logs...');
  await apiRequest('/rest/v1/moderation_logs', {
    method: 'POST',
    headers: { Prefer: 'return=minimal' },
    body: JSON.stringify(logs),
  });
  console.log(`   ✔ Inserted ${logs.length} moderation logs.`);

  // ==========================================================================
  // STEP 9: INSERT MODERATION / SYSTEM NOTIFICATIONS
  // ==========================================================================
  const notifications = [
    {
      id: makeUuid(6, 1),
      user_id: userIds.user2,
      type: 'warning',
      message: 'FINAL WARNING: You received strike 2 for spamming commercial offers. A 3rd strike will trigger a 7-day suspension.',
      related_rant_id: makeUuid(1, 20),
      is_read: false,
      created_at: daysAgo(15),
    },
    {
      id: makeUuid(6, 2),
      user_id: userIds.user3,
      type: 'suspension',
      message: 'Your account has been suspended for 7 days due to receiving 3 strikes (Harassment of referee).',
      related_rant_id: makeUuid(1, 19),
      is_read: false,
      created_at: daysAgo(12),
    },
    {
      id: makeUuid(6, 3),
      user_id: userIds.user4,
      type: 'system',
      message: 'Welcome to Picklerant! Your first 3 rants will be reviewed by court moderators before appearing publicly.',
      related_rant_id: makeUuid(1, 16),
      is_read: false,
      created_at: hoursAgo(5),
    },
  ];

  console.log('🔔 Inserting disciplinary & welcome notifications...');
  await apiRequest('/rest/v1/notifications', {
    method: 'POST',
    headers: { Prefer: 'return=minimal' },
    body: JSON.stringify(notifications),
  });
  console.log(`   ✔ Inserted ${notifications.length} notifications (plus automatic trigger notifications for reactions & comments).`);

  console.log('\n🎉 Picklerant Supabase seed completed successfully!');
  console.log('   You can now log in with any of the Quick Demo Login chips in the app:');
  console.log(`   - Admin:              admin@picklerant.com / ${PASSWORDS.admin}`);
  console.log(`   - Moderator 1:        mod1@picklerant.com  / ${PASSWORDS.moderator}`);
  console.log(`   - Moderator 2:        mod2@picklerant.com  / ${PASSWORDS.moderator}`);
  console.log(`   - Dink Master (Pro):  dink@picklerant.com  / ${PASSWORDS.user}`);
  console.log(`   - Banger Bill (2x⚡): bill@picklerant.com  / ${PASSWORDS.user}`);
  console.log(`   - Salty Sam (Susp.):  sam@picklerant.com   / ${PASSWORDS.user}`);
  console.log(`   - Rookie Reese (New): reese@picklerant.com / ${PASSWORDS.user}`);
  console.log(`   - Volley Val (Int.):  val@picklerant.com   / ${PASSWORDS.user}`);
}

main().catch((err) => {
  console.error('\n❌ Seed script failed:', err.message || err);
  process.exit(1);
});
