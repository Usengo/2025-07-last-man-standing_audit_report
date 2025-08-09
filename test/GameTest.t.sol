// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/Game.sol";

contract GameTest is Test {
    Game game;
    address player1 = address(0x1);
    address player2 = address(0x2);

    function setUp() public {
        // claimFee = 1 ether, grace = 60s, feeIncrease=10%, platformFee=5%
        game = new Game(1 ether, 60, 10, 5);
    }

   function test_ClaimThrone_Bug_CurrentLogic() public {
    vm.deal(player1, 10 ether);
    vm.deal(player2, 20 ether);

    // Player 1 claims the throne first
    vm.startPrank(player1);
    game.claimThrone{value: game.claimFee()}();

    // Player 1 tries to claim again - should revert
    uint256 currentFee = game.claimFee(); // Get fee first
    vm.expectRevert(bytes("Game: You are already the king.")); // Expect revert right before the call
    game.claimThrone{value: currentFee}(); // This call should revert
    vm.stopPrank();

    // Player 2 claims - should succeed
    vm.startPrank(player2);
    game.claimThrone{value: game.claimFee()}();
    vm.stopPrank();
}
}
