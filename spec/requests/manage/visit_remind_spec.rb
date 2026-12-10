require 'rails_helper'

describe 'Manage::VisitsController#remind', type: :request do
  def login_as(user)
    token = SecureRandom.uuid
    token_hash = Digest::SHA256.hexdigest(token)
    auth_system = AuthenticationSystem.find_by(type: 'password') ||
      AuthenticationSystem.create!(id: 'password',
                                   name: 'leihs password',
                                   type: 'password')
    UserSession.create!(user: user,
                        authentication_system: auth_system,
                        token_hash: token_hash)
    cookies[Leihs::Constants::USER_SESSION_COOKIE_NAME] = token
  end

  before :example do
    allow_any_instance_of(ActionController::Base)
      .to receive(:verify_authenticity_token).and_return(true)

    @inventory_pool = FactoryBot.create(:inventory_pool)
    @manager = FactoryBot.create(:lending_manager,
                                  inventory_pool: @inventory_pool)
    login_as(@manager)

    items = Array.new(2) { FactoryBot.create(:item, owner: @inventory_pool) }
    contract = FactoryBot.create(:open_contract,
                                  inventory_pool: @inventory_pool,
                                  items: items,
                                  start_date: 5.days.ago.to_date,
                                  end_date: 2.days.ago.to_date)
    @dropped_off, @kept = contract.reservations.order(:id).to_a
    @dropped_off.update_columns(sent_back_to_main_location_at: 1.day.ago)
    @visit = Visit.take_back.find_by!(user_id: contract.user_id,
                                      inventory_pool_id: @inventory_pool.id)
  end

  def remind
    post "/manage/#{@inventory_pool.id}/visits/#{@visit.id}/remind"
  end

  it 'reminds only about reservations not dropped off at a pickup location' do
    expect(Mailer).to receive(:remind_user)
      .with(@kept.user, [@kept], [@visit.id])

    remind

    expect(response).to have_http_status(:ok)
  end

  it 'does not remind when all reservations were dropped off at a pickup location' do
    @kept.update_columns(sent_back_to_main_location_at: 1.day.ago)
    expect(Mailer).not_to receive(:remind_user)

    remind

    expect(response).to have_http_status(:ok)
  end
end
