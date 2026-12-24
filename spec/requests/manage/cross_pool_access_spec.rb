require 'rails_helper'

describe 'Manage access to objects of another inventory pool', type: :request do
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
    @other_pool = FactoryBot.create(:inventory_pool)
    @manager = FactoryBot.create(:inventory_manager, inventory_pool: @pool)
    login_as(@manager)
  end

  def base
    "/manage/#{@pool.id}"
  end

  context 'orders' do
    before :example do
      @order = FactoryBot.create(:order, state: :submitted,
                                         inventory_pool: @other_pool)
    end

    it 'cannot be read' do
      get "#{base}/orders/#{@order.id}/edit"
      expect(response).to have_http_status(:not_found)
    end

    it 'cannot be updated' do
      put "#{base}/orders/#{@order.id}", params: { purpose: 'changed' }, as: :json
      expect(response).to have_http_status(:not_found)
      expect(@order.reload.purpose).not_to eq 'changed'
    end

    it 'cannot be approved or rejected' do
      post "#{base}/orders/#{@order.id}/approve", as: :json
      expect(response).to have_http_status(:not_found)
      post "#{base}/orders/#{@order.id}/reject", params: { comment: 'x' }, as: :json
      expect(response).to have_http_status(:not_found)
      expect(@order.reload.state).to eq 'submitted'
    end

    it 'of the own pool can be updated' do
      order = FactoryBot.create(:order, state: :submitted, inventory_pool: @pool)
      put "#{base}/orders/#{order.id}", params: { purpose: 'changed' }, as: :json
      expect(response).to have_http_status(:ok)
      expect(order.reload.purpose).to eq 'changed'
    end
  end

  context 'contracts' do
    it 'of another pool cannot be printed' do
      contract = FactoryBot.create(:open_contract, inventory_pool: @other_pool)
      ['', '/value_list', '/picking_list'].each do |suffix|
        get "#{base}/contracts/#{contract.id}#{suffix}"
        expect(response).to have_http_status(:not_found)
      end
    end

    it 'of the own pool can be printed' do
      contract = FactoryBot.create(:open_contract, inventory_pool: @pool)
      get "#{base}/contracts/#{contract.id}"
      expect(response).to have_http_status(:ok)
    end

    it 'of another pool containing an own item can be printed' do
      item = FactoryBot.create(:item, owner: @pool, inventory_pool: @other_pool)
      contract = FactoryBot.create(:open_contract, inventory_pool: @other_pool,
                                                   items: [item])
      get "#{base}/contracts/#{contract.id}"
      expect(response).to have_http_status(:ok)
    end
  end

  context 'items' do
    before :example do
      @foreign_item = FactoryBot.create(:item, owner: @other_pool)
    end

    it 'cannot be listed as created items' do
      get "#{base}/items/create_multiple/result", params: { ids: [@foreign_item.id] }
      expect(response).to have_http_status(:not_found)
    end

    it 'cannot be added as child to an own package' do
      package = FactoryBot.create(:item, owner: @pool,
                                         model: FactoryBot.create(:package_model))
      put "#{base}/items/#{package.id}",
          params: { item: { note: 'x' }, child_items: [@foreign_item.id] },
          as: :json
      expect(response).not_to have_http_status(:ok)
      expect(@foreign_item.reload.parent_id).to be_nil
    end
  end

  context 'models' do
    it 'cannot change items of another pool through nested attributes' do
      item = FactoryBot.create(:item, owner: @other_pool)
      put "#{base}/models/#{item.model_id}",
          params: { model: { product: item.model.product,
                             items_attributes: { '0' => { id: item.id,
                                                          note: 'changed' } } } },
          as: :json
      expect(item.reload.note).not_to eq 'changed'
    end
  end
end
