//
//  ProfileView+Subviews.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import PhotosUI
import SwiftUI
import iOSModelsKit

// MARK: - Loaded Container

struct ProfileLoadedView: View {
    let saved: User
    @Binding var draft: User
    let isEditing: Bool
    let onAvatarPick: (Data?) -> Void
    let onBannerPick: (Data?) -> Void
    let onAthleteTypeSelected: (AthleteType) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ProfileHero(
                    saved: saved,
                    draft: $draft,
                    isEditing: isEditing,
                    onAvatarPick: onAvatarPick,
                    onBannerPick: onBannerPick
                )

                SectionHeader("PERSONAL")
                PersonalCard(saved: saved, draft: $draft, isEditing: isEditing)

                SectionHeader("ACTIVITY")
                ActivityCard(
                    saved: saved,
                    draft: $draft,
                    isEditing: isEditing,
                    onSelectAthleteType: onAthleteTypeSelected
                )

                SectionHeader("ABOUT")
                AboutCard(saved: saved, draft: $draft, isEditing: isEditing)
            }
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .animation(.easeInOut(duration: 0.22), value: isEditing)
    }
}

// MARK: - Hero

struct ProfileHero: View {
    let saved: User
    @Binding var draft: User
    let isEditing: Bool
    let onAvatarPick: (Data?) -> Void
    let onBannerPick: (Data?) -> Void

    var body: some View {
        if isEditing {
            ProfileHeroEditMode(
                draft: $draft,
                onAvatarPick: onAvatarPick,
                onBannerPick: onBannerPick
            )
        } else {
            ProfileHeroViewMode(user: saved)
        }
    }
}

struct ProfileHeroViewMode: View {
    let user: User

    var body: some View {
        ZStack(alignment: .topLeading) {
            ProfileBanner(imageData: user.bannerImageData)

            AvatarView(user: user)
                .frame(width: 92, height: 92)
                .padding(.leading, 20)
                .padding(.top, 84)

            VStack(alignment: .leading, spacing: 4) {
                Text(user.displayName)
                    .font(.title2)
                    .bold()
                    .foregroundStyle(Color(white: 0.23))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                HStack(spacing: 4) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(user.location)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.leading, 130)
            .padding(.top, 138)
            .padding(.trailing, 16)
        }
        .frame(height: 200)
    }
}

struct ProfileHeroEditMode: View {
    @Binding var draft: User
    let onAvatarPick: (Data?) -> Void
    let onBannerPick: (Data?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack(alignment: .topLeading) {
                BannerEditView(bannerData: draft.bannerImageData, onPick: onBannerPick)

                AvatarEditView(user: draft, onPick: onAvatarPick)
                    .frame(width: 92, height: 92)
                    .padding(.leading, 20)
                    .padding(.top, 84)
            }
            .frame(height: 176)

            HStack(spacing: 8) {
                NameField(placeholder: "First", text: $draft.firstName)
                NameField(placeholder: "Last", text: $draft.lastName)
            }
            .padding(.horizontal, 16)

            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(.secondary)
                TextField("Location", text: $draft.location)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(Color(.tertiarySystemFill))
            .clipShape(.rect(cornerRadius: 10))
            .padding(.horizontal, 16)
        }
    }
}

private struct ProfileBanner: View {
    let imageData: Data?

    var body: some View {
        Group {
            if let data = imageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.44, green: 0.69, blue: 0.99),
                        Color(red: 0.26, green: 0.39, blue: 0.97),
                        Color(red: 0.00, green: 0.32, blue: 0.83)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .frame(height: 130)
        .frame(maxWidth: .infinity)
        .clipped()
    }
}

private struct BannerEditView: View {
    let bannerData: Data?
    let onPick: (Data?) -> Void

    @State private var selectedItem: PhotosPickerItem?

    var body: some View {
        ProfileBanner(imageData: bannerData)
            .overlay(alignment: .bottomTrailing) {
                PhotosPicker(selection: $selectedItem, matching: .images) {
                    Image(systemName: "camera.fill")
                        .foregroundStyle(.white)
                        .font(.subheadline)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(.blue))
                        .overlay { Circle().stroke(.white, lineWidth: 2) }
                }
                .accessibilityLabel("Change banner image")
                .padding(12)
            }
            .onChange(of: selectedItem) { _, item in
                Task {
                    let data = try? await item?.loadTransferable(type: Data.self)
                    onPick(data)
                }
            }
    }
}

private struct NameField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        TextField(placeholder, text: $text)
            .multilineTextAlignment(.center)
            .padding(.vertical, 12)
            .padding(.horizontal, 10)
            .background(Color(.tertiarySystemFill))
            .clipShape(.rect(cornerRadius: 10))
            .font(.title3.bold())
    }
}

// MARK: - Avatar

struct AvatarView: View {
    let user: User

    var body: some View {
        ZStack {
            if let data = user.avatarImageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Color(.systemGray3)
                Text(user.initials)
                    .font(.largeTitle)
                    .bold()
                    .foregroundStyle(.white)
            }
        }
        .clipShape(.circle)
        .overlay {
            Circle().stroke(.white, lineWidth: 4)
        }
    }
}

private struct AvatarEditView: View {
    let user: User
    let onPick: (Data?) -> Void

    @State private var selectedItem: PhotosPickerItem?

    var body: some View {
        AvatarView(user: user)
            .overlay(alignment: .bottomTrailing) {
                PhotosPicker(selection: $selectedItem, matching: .images) {
                    Image(systemName: "camera.fill")
                        .foregroundStyle(.white)
                        .font(.subheadline)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(.blue))
                        .overlay { Circle().stroke(.white, lineWidth: 2) }
                }
                .accessibilityLabel("Change profile photo")
                .offset(x: 4, y: 4)
            }
            .onChange(of: selectedItem) { _, item in
                Task {
                    let data = try? await item?.loadTransferable(type: Data.self)
                    onPick(data)
                }
            }
    }
}

// MARK: - Personal Card

struct PersonalCard: View {
    let saved: User
    @Binding var draft: User
    let isEditing: Bool

    private var thirteenYearsAgo: Date {
        Calendar.current.date(byAdding: .year, value: -13, to: .now) ?? .now
    }

    var body: some View {
        FieldCard {
            VStack(spacing: 0) {
                ProfileRow(label: "Date of birth") {
                    if isEditing {
                        DatePicker(
                            "",
                            selection: $draft.dob,
                            in: ...thirteenYearsAgo,
                            displayedComponents: .date
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .tint(.blue)
                    } else {
                        Text(saved.dob.formatted(date: .long, time: .omitted))
                            .foregroundStyle(.primary)
                    }
                }

                Divider().padding(.leading, 16)

                ProfileRow(label: "Age") {
                    Text("\(isEditing ? draft.age : saved.age) years")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - Activity Card

struct ActivityCard: View {
    let saved: User
    @Binding var draft: User
    let isEditing: Bool
    let onSelectAthleteType: (AthleteType) -> Void

    var body: some View {
        FieldCard {
            if isEditing {
                AthleteTypePicker(selected: draft.athleteType, onSelect: onSelectAthleteType)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
            } else {
                ProfileRow(label: "Athlete type") {
                    HStack(spacing: 8) {
                        Text(saved.athleteType.emoji)
                        Text(saved.athleteType.displayName)
                            .foregroundStyle(.primary)
                    }
                }
            }
        }
    }
}

struct AthleteTypePicker: View {
    let selected: AthleteType
    let onSelect: (AthleteType) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(AthleteType.allCases, id: \.self) { type in
                AthleteTypeTile(type: type, isSelected: type == selected) {
                    onSelect(type)
                }
            }
        }
        .animation(.bouncy(duration: 0.25), value: selected)
    }
}

private struct AthleteTypeTile: View {
    let type: AthleteType
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                Text(type.emoji)
                    .font(.largeTitle)
                Text(type.displayName)
                    .font(.caption)
                    .bold()
                    .foregroundStyle(isSelected ? Color.blue : Color.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSelected ? Color.blue.opacity(0.12) : Color(.tertiarySystemFill))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(type.displayName)\(isSelected ? ", selected" : "")")
    }
}

// MARK: - About Card

struct AboutCard: View {
    let saved: User
    @Binding var draft: User
    let isEditing: Bool

    var body: some View {
        FieldCard {
            if isEditing {
                BioEditor(text: $draft.bio)
            } else {
                Group {
                    if saved.bio.isEmpty {
                        Text("No bio yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        Text(saved.bio)
                            .foregroundStyle(.primary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
    }
}

private struct BioEditor: View {
    @Binding var text: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .frame(minHeight: 120, alignment: .top)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

            // TextEditor has no native placeholder; overlay a faded prompt while empty.
            if text.isEmpty {
                Text("Write a short bio…")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 17)
                    .padding(.vertical, 16)
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - Reusable Containers

struct FieldCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(.rect(cornerRadius: 18))
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
            .padding(.horizontal, 16)
    }
}

struct SectionHeader: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.caption)
            .bold()
            .foregroundStyle(.secondary)
            .tracking(0.5)
            .padding(.leading, 20)
            .padding(.top, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ProfileRow<Trailing: View>: View {
    let label: String
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(minHeight: 48)
    }
}
