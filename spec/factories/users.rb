FactoryBot.define do
  factory :user do
    name { Faker::Lorem.characters(number: 6) }
    email { Faker::Internet.email }
    password { '1a' + Faker::Internet.password(min_length: 7, max_length: 20) }
    password_confirmation { password }

    trait :guest do
      name { 'ゲスト' }
      email { User::GUEST_EMAIL }
    end
  end
end
