require 'rails_helper'

describe 'Overdue take backs sent back by courier', type: :request do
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
    @inventory_pool = FactoryBot.create(:inventory_pool)
    @manager = FactoryBot.create(:lending_manager,
                                  inventory_pool: @inventory_pool)
    login_as(@manager)

    items = Array.new(2) { FactoryBot.create(:item, owner: @inventory_pool) }
    @contract = FactoryBot.create(:open_contract,
                                   inventory_pool: @inventory_pool,
                                   items: items,
                                   start_date: 5.days.ago.to_date,
                                   end_date: 2.days.ago.to_date)
    @reservations = @contract.reservations.to_a
  end

  def send_back(reservations)
    reservations.each do |r|
      r.update_columns(sent_back_to_main_location_at: 1.day.ago)
    end
  end

  describe 'user take back page' do
    def get_take_back
      get "/manage/#{@inventory_pool.id}/users/#{@contract.user_id}/take_back"
      expect(response).to have_http_status(:ok)
    end

    it 'shows the visit as overdue when partly sent back' do
      send_back(@reservations.first(1))
      get_take_back
      expect(response.body).to include('1 visit overdue')
    end

    it 'does not show the visit as overdue when fully sent back' do
      send_back(@reservations)
      get_take_back
      expect(response.body).not_to include('visit overdue')
    end
  end

  describe 'daily view' do
    def take_backs_button
      get "/manage/#{@inventory_pool.id}/daily"
      expect(response).to have_http_status(:ok)
      Nokogiri::HTML(response.body).at_css('a[href*="tab=take_back"]')
    end

    it 'counts a take back partly sent back as overdue' do
      send_back(@reservations.first(1))
      expect(take_backs_button.at_css('.badge.red')&.text).to eq '1'
    end

    it 'keeps the button but not the overdue badge when fully sent back' do
      send_back(@reservations)
      button = take_backs_button
      expect(button).to be_present
      expect(button.at_css('.badge.red')).to be_nil
    end
  end
end
