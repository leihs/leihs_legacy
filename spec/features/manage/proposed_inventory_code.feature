Feature: Proposed inventory code

  Background:
    Given personas dump is loaded

  @manage_proposed_inventory_code
  Scenario: Proposing a fresh code after the initial one was taken meanwhile
    Given I am Mike
    And I open the page for creating a new item
    When an item with the proposed inventory code is created meanwhile
    And I click on "last used +1"
    Then the inventory code field contains a new free code
