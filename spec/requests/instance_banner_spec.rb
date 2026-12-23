require 'rails_helper'

RSpec.describe 'instance banner', type: :request do
  def sign_in(user)
    token = SecureRandom.uuid
    real_now = ActiveRecord::Base.connection.select_value('SELECT now()')
    UserSession.create!(
      user: user,
      authentication_system: AuthenticationSystem.find_by!(id: 'password'),
      token_hash: Digest::SHA256.hexdigest(token),
      created_at: real_now
    )
    cookies[Leihs::Constants::USER_SESSION_COOKIE_NAME] = token
  end

  def set_banner(text, color = 'red')
    SystemAndSecuritySetting.first
      .update!(instance_banner_text: text, instance_banner_color: color)
  end

  let(:pool) { FactoryBot.create(:inventory_pool) }
  let(:manager) { FactoryBot.create(:lending_manager, inventory_pool: pool) }
  let(:doc) { Nokogiri::HTML(response.body) }

  before { sign_in(manager) }

  example 'no banner and no noindex when the text is not set' do
    get "/manage/#{pool.id}/daily"

    expect(response).to have_http_status(:ok)
    expect(response.headers['X-Robots-Tag']).to be_nil
    expect(doc.at_css('#leihs-instance-banner')).to be_nil
  end

  example 'banner, noindex and print rule when set' do
    set_banner 'STAGING <b>x</b>', '#ffd700'

    get "/manage/#{pool.id}/daily"

    expect(response).to have_http_status(:ok)
    expect(response.headers['X-Robots-Tag']).to eq 'noindex, nofollow'
    banners = doc.css('body > #leihs-instance-banner')
    expect(banners.map(&:text)).to eq ['STAGING <b>x</b>']
    expect(banners.first['style']).to include 'background-color:#ffd700;color:#000;'
    expect(doc.at_css("head > meta[name='robots']")['content'])
      .to eq 'noindex,nofollow'
    expect(doc.css('head > style').map(&:text).join)
      .to include '@media print { #leihs-instance-banner { display: none; } }'
  end

  example 'JSON responses only get the header' do
    set_banner 'STAGING'

    get "/manage/#{pool.id}/contracts.json"

    expect(response).to have_http_status(:ok)
    expect(response.headers['X-Robots-Tag']).to eq 'noindex, nofollow'
    expect(response.body).not_to include 'leihs-instance-banner'
  end
end
