# coding: UTF-8

FactoryBot.define do

  factory :setting do
    local_currency_string { 'CHF' }
    contract_lending_party_string { "Your\nAddress\nHere" }
    email_signature { 'Das PZ-leihs Team' }
    logo_url { '/assets/image-logo-zhdk.png' }
  end

end
