const { jestConfig } = require("@salesforce/sfdx-lwc-jest/config");

module.exports = {
  ...jestConfig,
  moduleNameMapper: {
    ...(jestConfig.moduleNameMapper || {}),
    "^c/profileDesignTokens$":
      "<rootDir>/force-app/main/default/lwc/profileDesignTokens/profileDesignTokens.css"
  },
  modulePathIgnorePatterns: ["<rootDir>/.localdevserver"]
};
