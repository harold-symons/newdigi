import Foundation

enum LocalizedStrings {
    // MARK: - Auth Flow
    enum Auth {
        static let welcomeTitle = "Welcome to digi"
        static let emailSubtitle = "Use your email to create or access your account."
        static let emailPlaceholder = "Email address"
        static let passwordPlaceholder = "Password"
        static let passwordRequirement = "Use at least 8 characters."
        static let nameFieldPlaceholder = "Full name"
        static let nameNotice = "This is the name your circles will see."

        static let signInButton = "Sign in"
        static let createAccountButton = "Create account"
        static let signInTab = "Sign In"
        static let signUpTab = "Create Account"
        static let haveAccountPrompt = "Already have an account?"
        static let needAccountPrompt = "Need an account?"
        static let toggleToSignIn = "Sign in"
        static let toggleToSignUp = "Create one"

        static let continueButton = "Continue"
        static let successMessage = "You're signed in."
    }

    // MARK: - Errors
    enum Errors {
        static let invalidPhone = "Please enter a valid phone number"
        static let missingPhone = "Missing phone number"
        static let enterCode = "Enter the code we sent via SMS"
        static let missingSession = "Missing session"
        static let enterName = "Tell us how to address you"
        static let invalidEmail = "Please enter a valid email address"
        static let passwordTooShort = "Password must be at least 8 characters"
    }

    // MARK: - General
    enum General {
        static let errorTitle = "Something went wrong"
        static let dismiss = "OK"
    }

    // MARK: - Circles
    enum Circles {
        static let title = "Circles"
        static let searchPlaceholder = "Type a name"

        // Tabs
        static let tabYourCircles = "Your Circles"

        // Actions
        static let createCircle = "Create Circle"
        static let dropToCreate = "Drop or click to create circle"
        static let sort = "Sort"
        static let sortRecentlyAdded = "Recently Added"
        static let sortAlphabetical = "Alphabetical"

        // Modal
        static let createCircleTitle = "Create a circle"
        static let circleNamePlaceholder = "Circle name"
        static let createEmptyCircle = "Create empty circle"
        static let cancel = "Cancel"
        static let select = "Select"
        static let done = "Done"

        // Empty states
        static let noPeopleYet = "No people yet."
        static let addPersonToStart = "Add a person to get started."
        static let noCirclesYet = "No circles yet."

        // Counts
        static func memberCount(_ count: Int) -> String {
            count == 1 ? "1 person" : "\(count) people"
        }

        static func selectedCount(_ count: Int) -> String {
            "\(count) selected"
        }

        // Errors
        static let couldntAddToCircle = "Couldn't add to circle. Try again."
        static let couldntCreateCircle = "Couldn't create circle. Try again."
        static let circleNameTooShort = "Circle name must be 2-30 characters"
    }
}
