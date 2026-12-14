// Create (or update) the Firebase Auth account a seismic node uses to write
// /readings and /sensors. The database rules only accept those writes from a
// user with the custom claim `sensor: true`.
//
//   $env:GOOGLE_APPLICATION_CREDENTIALS = "C:\path\outside\repo\service-account.json"
//   $env:FIREBASE_PROJECT_ID = "seismic-monitoring-system"
//   npm run bootstrap:sensor                       # default node account
//   npm run bootstrap:sensor -- --reset-password   # new password for an existing account
//
// Optional env: SENSOR_EMAIL (default sensor-banaybanay-01@seismic.app),
//               SENSOR_PASSWORD (default: a random one, printed ONCE).
//
// A sensor account is never an admin: the script refuses an account that has
// the `admin` claim, so a node's password can't be used to edit announcements.

const crypto = require('node:crypto');
const { applicationDefault, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

const email = process.env.SENSOR_EMAIL || 'sensor-banaybanay-01@seismic.app';
const projectId = process.env.FIREBASE_PROJECT_ID;
const resetPassword = process.argv.includes('--reset-password');

function newPassword() {
  // 24 characters from base64url: about 144 bits, no shell-unfriendly symbols.
  return crypto.randomBytes(18).toString('base64url');
}

async function main() {
  if (!projectId) {
    throw new Error('Set FIREBASE_PROJECT_ID before provisioning the account.');
  }
  if (!process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    throw new Error(
      'Set GOOGLE_APPLICATION_CREDENTIALS to the service-account key (kept outside the repo).',
    );
  }

  initializeApp({ credential: applicationDefault(), projectId });
  const auth = getAuth();

  let user = null;
  try {
    user = await auth.getUserByEmail(email);
    console.log(`Using existing Firebase Auth user: ${email}`);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') {
      throw error;
    }
  }

  if (user && user.customClaims && user.customClaims.admin) {
    throw new Error(
      `${email} has the admin claim. Use a separate account for the sensor node.`,
    );
  }

  let password = null;
  if (!user) {
    password = process.env.SENSOR_PASSWORD || newPassword();
    if (password.length < 12) {
      throw new Error('SENSOR_PASSWORD must be at least 12 characters.');
    }
    user = await auth.createUser({ email, password, emailVerified: true });
    console.log(`Created Firebase Auth user: ${email}`);
  } else if (resetPassword) {
    password = process.env.SENSOR_PASSWORD || newPassword();
    if (password.length < 12) {
      throw new Error('SENSOR_PASSWORD must be at least 12 characters.');
    }
    await auth.updateUser(user.uid, { password });
    console.log('Password reset.');
  }

  await auth.setCustomUserClaims(user.uid, { ...user.customClaims, sensor: true });
  console.log('Granted the sensor custom claim.');

  console.log('');
  console.log(`  uid:      ${user.uid}`);
  console.log(`  email:    ${email}`);
  if (password) {
    console.log(`  password: ${password}`);
    console.log('');
    console.log('  This password is shown ONCE. Enter it on the node, then clear this window:');
  } else {
    console.log('');
    console.log('  Password unchanged (use --reset-password for a new one). On the node:');
  }
  console.log('    ssh opi');
  console.log('    cd ~/seismic-node && python3 -m uplink.main set-credentials');
}

main().catch((error) => {
  console.error('Sensor account provisioning failed:', error.message || error);
  process.exitCode = 1;
});
