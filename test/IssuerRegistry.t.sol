// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {IssuerRegistry} from "../src/IssuerRegistry.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract IssuerRegistryTest is Test {
    IssuerRegistry internal registry;
    address internal owner = address(0xA11CE);
    address internal bu = address(0xB0570);
    address internal mit = address(0x31337);
    address internal rando = address(0xDEAD);

    event IssuerAdded(address indexed issuer);
    event IssuerRemoved(address indexed issuer);

    function setUp() public {
        vm.prank(owner);
        registry = new IssuerRegistry(owner);
    }

    // ---------- positive ----------

    function test_AddIssuer_Success() public {
        vm.expectEmit(true, false, false, true);
        emit IssuerAdded(bu);
        vm.prank(owner);
        registry.addIssuer(bu);
        assertTrue(registry.isIssuer(bu));
    }

    function test_RemoveIssuer_Success() public {
        vm.startPrank(owner);
        registry.addIssuer(bu);
        registry.removeIssuer(bu);
        vm.stopPrank();
        assertFalse(registry.isIssuer(bu));
    }

    // ---------- negative ----------

    function test_RevertWhen_NonOwnerAddsIssuer() public {
        vm.expectRevert();
        vm.prank(rando);
        registry.addIssuer(bu);
    }

    function test_RevertWhen_AddingZeroAddress() public {
        vm.expectRevert(IssuerRegistry.ZeroAddress.selector);
        vm.prank(owner);
        registry.addIssuer(address(0));
    }

    function test_RevertWhen_AddingExistingIssuer() public {
        vm.startPrank(owner);
        registry.addIssuer(bu);
        vm.expectRevert(abi.encodeWithSelector(IssuerRegistry.AlreadyIssuer.selector, bu));
        registry.addIssuer(bu);
        vm.stopPrank();
    }

    function test_RevertWhen_RemovingUnknownIssuer() public {
        vm.expectRevert(abi.encodeWithSelector(IssuerRegistry.NotIssuer.selector, mit));
        vm.prank(owner);
        registry.removeIssuer(mit);
    }

    function test_RevertWhen_RemovingZeroAddress() public {
        vm.expectRevert(abi.encodeWithSelector(IssuerRegistry.NotIssuer.selector, address(0)));
        vm.prank(owner);
        registry.removeIssuer(address(0));
    }

    // ---------- edge ----------

    function testFuzz_AddIssuer_RandomAddress(address issuer) public {
        vm.assume(issuer != address(0));

        vm.prank(owner);
        registry.addIssuer(issuer);

        assertTrue(registry.isIssuer(issuer));
    }

    function test_OwnershipTransfer_RoundTrip() public {
        vm.prank(owner);
        registry.transferOwnership(mit);

        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, owner));
        vm.prank(owner);
        registry.addIssuer(bu);

        vm.prank(mit);
        registry.addIssuer(bu);

        assertTrue(registry.isIssuer(bu));
    }
}
