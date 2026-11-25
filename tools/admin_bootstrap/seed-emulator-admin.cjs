const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

const projectId = process.env.FIREBASE_PROJECT_ID;
const emulatorHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const email = 'test-admin@seismic.local';
const password = 'SeismicTest123!';

async function main() {
  if (!projectId || !projectId.startsWith('demo-')) {
    throw new Error('Use a Firebase Emulator project ID starting with "demo-".');
  }
  if (!['localhost:9099', '127.0.0.1:9099'].includes(emulatorHost)) {
    throw new Error(
      'FIREBASE_AUTH_EMULATOR_HOST must point to the local Auth Emulator.',
    );
  }

  initializeApp({ projectId });
  const auth = getAuth();
  let user;

  try {
    user = await auth.getUserByEmail(email);
    user = await auth.updateUser(user.uid, { password });
    console.log(`Reset emulator test account password for ${email}.`);
  } catch (error) {
    if (error.code !== 'auth/user-not-found') {
      throw error;
    }
    user = await auth.createUser({ email, password });
    console.log(`Created emulator test account: ${email}`);
  }

  await auth.setCustomUserClaims(user.uid, {
    ...user.customClaims,
    admin: true,
  });
  console.log('Granted the admin claim in the local Auth Emulator.');
}

main().catch((error) => {
  console.error('Could not seed the emulator admin account:', error);
  process.exitCode = 1;
});
