const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Greeter", function () {
	it("Should return the new greeting once it's changed", async function () {
		const Greeter = await ethers.getContractFactory("Greeter");

		expect(await greeter.greet()).to.equal("Hola, mundo!");
	});
});
