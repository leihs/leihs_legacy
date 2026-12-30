require 'rails_helper'

# Parameters of list requests are values: an id, a search term, the name of
# a column to sort by, one of a few known filters. Whatever is sent, it is
# used as such a value or not at all; a list request never changes data.
describe 'Parameters of manage list requests', type: :request do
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

  QUOTED = "x') OR ('1'='1".freeze

  before :example do
    allow_any_instance_of(ActionController::Base)
      .to receive(:verify_authenticity_token).and_return(true)

    @pool = FactoryBot.create(:inventory_pool)
    @manager = FactoryBot.create(:group_manager, inventory_pool: @pool)
    @customer = FactoryBot.create(:customer, inventory_pool: @pool)
    login_as(@manager)
  end

  def base
    "/manage/#{@pool.id}"
  end

  def json
    JSON.parse(response.body)
  end

  def expect_no_database_text
    expect(response.body).not_to include 'PG::'
    expect(response.body).not_to match(/syntax error|SELECT .* FROM/i)
  end

  context 'users, parameter role' do
    it 'filters by a role' do
      get "#{base}/users", params: { role: 'customers', format: :json }
      expect(response).to have_http_status(:ok)
      expect(json.map { |u| u['id'] }).to eq [@customer.id]
    end

    it 'is not the name of any other method' do
      access_rights = AccessRight.count
      %w[delete_all destroy_all].each do |role|
        get "#{base}/users", params: { role: role, format: :json }
        expect(response).to have_http_status(:ok)
        expect(json).to eq []
      end
      expect(AccessRight.count).to eq access_rights
      expect(User.count).to be >= 2
    end
  end

  context 'categories, parameter include' do
    before :example do
      @category = FactoryBot.create(:category)
    end

    it 'includes whether a category is used' do
      get "#{base}/categories", params: { include: { 'used?' => 'true' }, format: :json }
      expect(response).to have_http_status(:ok)
      expect(json.find { |c| c['id'] == @category.id }).to have_key 'used?'
    end

    it 'does not call any other method' do
      get "#{base}/categories",
          params: { include: { destroy: 'true', delete: 'true' }, format: :json }
      expect(response).to have_http_status(:ok)
      expect(Category.find_by(id: @category.id)).to be_present
      expect(json.find { |c| c['id'] == @category.id }.keys)
        .not_to include('destroy', 'delete')
    end
  end

  context 'visits, parameter search_term' do
    it 'is a text to search for' do
      ["o'brien", QUOTED].each do |term|
        get "#{base}/visits",
            params: { search_term: term, type: 'take_back', paginate: 'false',
                      offset: '0', limit: '20', format: :json }
        expect(response).to have_http_status(:ok)
        expect(json).to eq []
      end
    end
  end

  context 'partitions, parameter model_ids' do
    before :example do
      @model = FactoryBot.create(:model)
      FactoryBot.create(:item, owner: @pool, model: @model)
      other_pool = FactoryBot.create(:inventory_pool)
      @other_model = FactoryBot.create(:model)
      FactoryBot.create(:item, owner: other_pool, model: @other_model)
    end

    it 'returns the partitions of the given models' do
      get "#{base}/partitions", params: { model_ids: [@model.id], format: :json }
      expect(response).to have_http_status(:ok)
      expect(json.map { |p| p['model_id'] }.uniq).to eq [@model.id]
    end

    it 'takes each id as a value' do
      get "#{base}/partitions", params: { model_ids: [QUOTED], format: :json }
      expect(response).not_to have_http_status(:ok)
      expect_no_database_text
    end
  end

  context 'options and templates, parameters sort and order' do
    before :example do
      @b = FactoryBot.create(:option, inventory_pool: @pool, product: 'Bbb')
      @a = FactoryBot.create(:option, inventory_pool: @pool, product: 'Aaa')
    end

    # options have a default order by name; the parameters add to it
    it 'accepts a column to sort options and templates by' do
      %w[asc desc].each do |order|
        get "#{base}/options", params: { sort: 'product', order: order, format: :json }
        expect(response).to have_http_status(:ok)
        expect(json.map { |o| o['id'] }).to match_array [@a.id, @b.id]

        get "#{base}/templates", params: { sort: 'name', order: order, format: :json }
        expect(response).to have_http_status(:ok)
      end
    end

    it 'ignores a sort parameter which is not a column' do
      ['pg_sleep(3)', 'length(product)', 'product; select 1'].each do |sort|
        started = Time.zone.now
        get "#{base}/options", params: { sort: sort, order: 'asc', format: :json }
        expect(response).to have_http_status(:ok)
        expect(json.map { |o| o['id'] }).to match_array [@a.id, @b.id]
        expect(Time.zone.now - started).to be < 2

        get "#{base}/templates", params: { sort: sort, order: 'asc', format: :json }
        expect(response).to have_http_status(:ok)
        expect(Time.zone.now - started).to be < 2
      end
    end

    it 'takes any order which is not desc as asc' do
      started = Time.zone.now
      get "#{base}/options",
          params: { sort: 'product', order: 'asc, pg_sleep(3)', format: :json }
      expect(response).to have_http_status(:ok)
      expect(json.map { |o| o['id'] }).to match_array [@a.id, @b.id]
      expect(Time.zone.now - started).to be < 2
    end
  end

  context 'expert search, model filter' do
    it 'takes the id of the model as a value' do
      skip 'no field model_id in this database' unless Field.find_by(id: 'model_id')

      model = FactoryBot.create(:model)
      item = FactoryBot.create(:item, owner: @pool, model: model)
      FactoryBot.create(:item, owner: @pool)

      filters = ->(id) { [{ id: 'model_id', value: { id: id } }].to_json }

      get "#{base}/inventory/expert/index",
          params: { field_filters: filters.call(model.id), format: :json }
      expect(response).to have_http_status(:ok)
      expect(response.body).to include item.id

      get "#{base}/inventory/expert/index",
          params: { field_filters: filters.call(QUOTED), format: :json }
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include item.id
      expect_no_database_text
    end
  end
end
