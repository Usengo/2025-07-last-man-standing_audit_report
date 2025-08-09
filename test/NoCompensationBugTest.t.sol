// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/Game.sol";

contract NoCompensationBugTest is Test {
    Game game;
    address playerA = address(0x1);
    address playerB = address(0x2);

    function setUp() public {
        game = new Game(1 ether, 60, 10, 5);
        vm.deal(playerA, 5 ether);
        vm.deal(playerB, 5 ether);
    }

    function test_PreviousKingReceivesNothing_ShouldFailBeforeFix() public {
        vm.startPrank(playerA);
        game.claimThrone{value: game.claimFee()}();
        vm.stopPrank();

        vm.startPrank(playerB);
        game.claimThrone{value: game.claimFee()}();
        vm.stopPrank();

        vm.startPrank(playerA);
        vm.expectRevert("Game: No winnings to withdraw.");
        game.withdrawWinnings();
        vm.stopPrank();
    }

    function test_PreviousKingGetsCompensated_AfterFix() public {
        vm.startPrank(playerA);
        game.claimThrone{value: game.claimFee()}();
        vm.stopPrank();

        vm.startPrank(playerB);
        game.claimThrone{value: game.claimFee()}();
        vm.stopPrank();

        uint256 payout = game.pendingWinnings(playerA);
        assertGt(payout, 0);

        vm.startPrank(playerA);
        uint256 balBefore = playerA.balance;
        game.withdrawWinnings();
        uint256 balAfter = playerA.balance;
        vm.stopPrank();

        assertGt(balAfter, balBefore);
    }
}
