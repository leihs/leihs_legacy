require_relative '../shared/common_steps'
require_relative '../shared/login_steps'
require_relative '../shared/personas_dump_steps'

module Manage
  module Spec
    module ProposedInventoryCodeSteps
      include ::Spec::CommonSteps
      include ::Spec::LoginSteps
      include ::Spec::PersonasDumpSteps

      def inventory_code_input
        find("input[name='item[inventory_code]']")
      end

      step 'I open the page for creating a new item' do
        visit manage_new_item_path(@current_inventory_pool)
        wait_until { inventory_code_input.value.present? }
        @proposed_code = inventory_code_input.value
      end

      step 'an item with the proposed inventory code is created meanwhile' do
        FactoryBot.create(:item,
                          inventory_pool: @current_inventory_pool,
                          owner: @current_inventory_pool,
                          inventory_code: @proposed_code)
      end

      step 'the inventory code field contains a new free code' do
        expect(page).not_to have_field('item[inventory_code]', with: @proposed_code)
        expect(Item.where(inventory_code: inventory_code_input.value)).not_to exist
      end
    end
  end
end

RSpec.configure do |config|
  config.include Manage::Spec::ProposedInventoryCodeSteps,
                 manage_proposed_inventory_code: true
end
