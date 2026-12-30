require 'rails_helper'

# The manage pages hand data to their scripts: orders, users, parameters of
# the request. The scripts are written in CoffeeScript, where `#{...}` within
# a string is code. In data it is text, wherever the data comes from.
describe 'Data in the scripts of manage pages', type: :request do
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

    @pool = FactoryBot.create(:inventory_pool)
    @manager = FactoryBot.create(:lending_manager, inventory_pool: @pool)
    login_as(@manager)
  end

  def base
    "/manage/#{@pool.id}"
  end

  # `marker` stands for any expression; compiled as code it would show up
  # as `(marker(n))` in the script of the page
  def expect_data_is_text(n)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include "\\u0023{marker(#{n})}"
    expect(response.body).not_to include "(marker(#{n}))"
  end

  it 'the purpose of an order is text on the page of the order' do
    order = FactoryBot.create(:order, state: :submitted, inventory_pool: @pool,
                                      purpose: 'A purpose #{marker(1)} of a customer')
    FactoryBot.create(:reservation, order: order, user: order.user,
                                    inventory_pool: @pool, status: :submitted)
    get "#{base}/orders/#{order.id}/edit"
    expect_data_is_text(1)
  end

  it 'the parameter status is text in the list of orders' do
    get "#{base}/orders", params: { status: '#{marker(2)}' }
    expect_data_is_text(2)
  end

  it 'the parameter status is text in the list of contracts' do
    get "#{base}/contracts", params: { status: '#{marker(3)}' }
    expect_data_is_text(3)
  end

  it 'the search term is text in the search results' do
    get "#{base}/search/users", params: { search_term: '#{marker(4)}' }
    expect_data_is_text(4)
  end

  it 'pages without such data are rendered as before' do
    get "#{base}/orders"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include 'App.InventoryPool'
    expect(response.body).not_to include '\\u0023{'
  end
end
