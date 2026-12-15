const { jestConfig } = require("@salesforce/sfdx-lwc-jest/config");

module.exports = {
  ...jestConfig,
  moduleNameMapper: {
    ...(jestConfig.moduleNameMapper || {}),
    "^@salesforce/community/basePath$":
      "<rootDir>/force-app/test/jest-mocks/communityBasePath.js",
    "^c/profileDesignTokens$":
      "<rootDir>/force-app/main/default/lwc/profileDesignTokens/profileDesignTokens.css"
  },
  modulePathIgnorePatterns: ["<rootDir>/.localdevserver"]
};
