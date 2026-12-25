import Testing

@testable import DedicationsData

@Test
func blankFirebaseDisplayNamesBecomeAbsent() {
    #expect(FirebaseAuthenticationRepository.normalizedDisplayName(nil) == nil)
    #expect(FirebaseAuthenticationRepository.normalizedDisplayName("") == nil)
    #expect(FirebaseAuthenticationRepository.normalizedDisplayName(" \t\n") == nil)
    #expect(
        FirebaseAuthenticationRepository.normalizedDisplayName(" Administrator ")
            == " Administrator "
    )
}
