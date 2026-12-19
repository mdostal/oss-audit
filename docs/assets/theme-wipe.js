/* The theme change goes through the dostal-tools motion kit's themeWipe: the new theme spreads from the toggle.
   site.js owns the toggle and the storage key; it calls window.ossThemeWipe(apply, event) when this module is loaded.
   Without View Transitions (Firefox), or under reduced motion, the theme simply changes. */
import { themeWipe } from './motion-kit.js';
window.ossThemeWipe = (apply, event) => themeWipe(apply, { from: event });
