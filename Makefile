FIREBASE_CLI ?= npm --prefix Backend/rules-tests exec --offline -- firebase
FIREBASE_LOCAL_PROJECT ?= demo-dedications-local
CONFIGURATION ?= Debug
SIMULATOR ?= iPhone 17
# Listed folders, so that the formatter never walks a package build folder.
SWIFT_SOURCES = Sources Tests Apps Examples Packages/DedicationsFirebase/Sources Packages/DedicationsFirebase/Tests

.PHONY: admin-build admin-ui-test boundaries kit-api-check kit-integration-test samples scripts-test build check firebase-dev firebase-emulators firebase-measure-schema firebase-repositories-test firebase-rules-install firebase-rules-test firebase-seed firebase-validate format lint project test

build:
	swift build
	swift build --package-path Packages/DedicationsFirebase

test:
	swift test
	swift test --package-path Packages/DedicationsFirebase

admin-build:
	xcodebuild -project DedicationsManagement.xcodeproj \
		-scheme DedicationsAdmin \
		-configuration $(CONFIGURATION) \
		-destination 'generic/platform=iOS Simulator' \
		-derivedDataPath '$(CURDIR)/.build/DerivedData' \
		CODE_SIGNING_ALLOWED=NO \
		build

admin-ui-test:
	rm -rf build/ui-tests.xcresult
	xcodebuild -project DedicationsManagement.xcodeproj \
		-scheme DedicationsAdmin \
		-destination 'platform=iOS Simulator,name=$(SIMULATOR)' \
		-derivedDataPath '$(CURDIR)/.build/DerivedData' \
		-resultBundlePath build/ui-tests.xcresult \
		test

# Builds the UIKit sample, and builds, runs and photographs the SwiftUI one.
samples:
	xcodebuild -project DedicationsManagement.xcodeproj \
		-scheme KitSampleUIKit \
		-destination 'generic/platform=iOS Simulator' \
		-derivedDataPath '$(CURDIR)/.build/DerivedData' \
		CODE_SIGNING_ALLOWED=NO \
		build
	rm -rf build/sample-tests.xcresult
	xcodebuild -project DedicationsManagement.xcodeproj \
		-scheme KitSampleSwiftUI \
		-destination 'platform=iOS Simulator,name=$(SIMULATOR)' \
		-derivedDataPath '$(CURDIR)/.build/DerivedData' \
		-resultBundlePath build/sample-tests.xcresult \
		test

scripts-test:
	bash Scripts/test-copy-firebase-config.sh
	bash Scripts/test-check-module-boundaries.sh
	bash Scripts/test-check-deploy-target.sh
	node --test Backend/seed/seed-firestore.test.mjs Backend/rules-tests/demo-project.test.mjs

boundaries:
	bash Scripts/check-module-boundaries.sh

# Fails when the API that client apps use breaks against BASELINE, a git ref. A break that is
# meant is listed in the allowlist, where the review sees it.
BASELINE ?= origin/feature/dedications-management-foundation
kit-api-check:
	sh Scripts/check-kit-api.sh $(BASELINE)

# Reads the seeded emulator through DedicationsKit, under the real security rules.
kit-integration-test:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only firestore \
		"node Backend/seed/seed-firestore.mjs && DEDICATIONS_RUN_REST_INTEGRATION_TESTS=1 swift test --filter FirestoreRESTIntegrationTests"

lint:
	xcrun swift-format lint --strict --recursive $(SWIFT_SOURCES)

format:
	xcrun swift-format format --in-place --recursive $(SWIFT_SOURCES)

project:
	xcodegen generate

firebase-emulators:
	$(FIREBASE_CLI) emulators:start \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only auth,firestore

# Starts the emulators, seeds them and keeps them running until Ctrl+C.
firebase-dev:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only auth,firestore \
		--ui \
		"node Backend/seed/seed-firestore.mjs && echo 'Emulators are ready. Press Ctrl+C to stop.' && node -e 'setInterval(() => {}, 60000)'"

firebase-validate:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only firestore \
		'true'

firebase-rules-install:
	npm --prefix Backend/rules-tests install

firebase-measure-schema:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only firestore \
		'npm --prefix Backend/rules-tests run measure'

firebase-rules-test:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only auth,firestore \
		'npm --prefix Backend/rules-tests test'

# The tests run on a Simulator inside a host app, because Firebase Authentication needs the keychain.
firebase-repositories-test:
	$(FIREBASE_CLI) emulators:exec \
		--config firebase.json \
		--project $(FIREBASE_LOCAL_PROJECT) \
		--only auth,firestore \
		"TEST_RUNNER_DEDICATIONS_RUN_FIREBASE_INTEGRATION_TESTS=1 xcodebuild \
			-project DedicationsManagement.xcodeproj \
			-scheme DedicationsFirebaseTests \
			-destination 'platform=iOS Simulator,name=$(SIMULATOR)' \
			-derivedDataPath '$(CURDIR)/.build/DerivedData' \
			test"

firebase-seed:
	FIREBASE_PROJECT_ID=$(FIREBASE_LOCAL_PROJECT) \
		FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 \
		node Backend/seed/seed-firestore.mjs

check: boundaries lint test admin-build
